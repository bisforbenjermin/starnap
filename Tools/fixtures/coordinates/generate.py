#!/usr/bin/env python3
"""Generate the independent reference fixtures for Sources/Ephemeris (prompt P1b).

Truth comes from Skyfield (MIT) with a JPL development ephemeris, ERFA (BSD, the C port of the IAU
SOFA library) for single steps, python-sgp4 (MIT) for TEME vectors, and IERS data files pinned by
version. Nothing here imports Starnap code, so the Swift tests never compare the code with itself.

    pip install -r requirements.txt
    python3 generate.py                 # DE421 from the pinned skyfield-data wheel, IERS from astropy-iers-data
    python3 generate.py --ephemeris /path/to/de440s.bsp   # once ssd.jpl.nasa.gov is reachable

Writes JSON files to Tests/EphemerisTests/Fixtures/. Output is deterministic: sorted keys, fixed
rounding, cases sorted. Never hand-edit the output; change this script and regenerate.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import importlib.metadata as md
import json
import math
import pathlib
import sys

import erfa
import numpy as np
from jplephem.spk import SPK
from sgp4.api import WGS72, Satrec
from skyfield.api import EarthSatellite, Loader, Star, wgs84
from skyfield.earthlib import refract as skyfield_refract
from skyfield.earthlib import refraction as skyfield_refraction
from skyfield.sgp4lib import theta_GMST1982

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = ROOT / "Tests" / "EphemerisTests" / "Fixtures"
J2000 = 2451545.0

# Sites and times: README.md next to this script explains why each was chosen.
SITES = {
    "greenwich": (51.4769, -0.0005, 46.0),
    "mauna_kea": (19.8207, -155.4681, 4205.0),
    "sydney": (-33.8688, 151.2093, 58.0),
    "tromso": (69.6492, 18.9553, 10.0),
    "quito": (-0.1807, -78.4678, 2850.0),
    "denver": (39.7392, -104.9903, 1609.0),
}
TIMES = [
    "2000-01-01T12:00:00Z", "2016-12-31T23:59:59Z", "2017-01-01T00:00:01Z", "2024-03-20T03:06:00Z",
    "2026-06-21T12:00:00Z", "2026-12-10T06:00:00Z", "2030-01-01T00:00:00Z", "2035-07-01T18:30:00Z",
]
EXTRA_TIMESCALE_TIMES = [
    "1800-01-01T00:00:00Z", "1850-07-01T00:00:00Z", "1900-01-01T00:00:00Z", "1925-01-01T00:00:00Z",
    "1950-01-01T00:00:00Z", "1960-01-01T00:00:00Z", "1965-06-01T00:00:00Z", "1971-12-31T23:59:59Z",
    "1972-01-01T00:00:00Z", "2015-06-30T23:59:59Z", "2015-07-01T00:00:00Z", "2027-03-01T00:00:00Z",
    "2050-01-01T00:00:00Z", "2100-01-01T00:00:00Z",
]
SITES_HEADER = {k: {"lat_deg": v[0], "lon_deg": v[1], "height_m": v[2]} for k, v in SITES.items()}
BODIES = ["sun", "moon", "mercury", "venus", "mars", "jupiter", "saturn", "uranus", "neptune"]
SKYFIELD_BODY = {"jupiter": "jupiter barycenter", "saturn": "saturn barycenter",
                 "uranus": "uranus barycenter", "neptune": "neptune barycenter"}
STANDARD = (10.0, 1010.0)  # temperature C, pressure hPa (Atmosphere.standard)
RATE_STEP_S = 0.05  # half-width of the central difference used for reference angular velocities


def r9(x: float) -> float:
    return round(float(x), 9)


def r6(x: float) -> float:
    return round(float(x), 6)


def sha256(path: pathlib.Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def parse_utc(s: str) -> tuple[int, int, int, int, int, int]:
    d = dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ")
    return d.year, d.month, d.day, d.hour, d.minute, d.second


def jd_utc_posix(s: str) -> float:
    """Julian date of a UTC string the way Foundation's Date counts it (no leap seconds)."""
    d = dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)
    delta = d - dt.datetime(1970, 1, 1, tzinfo=dt.timezone.utc)
    return 2440587.5 + (delta.days + delta.seconds / 86400.0)


def unit_vector(alt_deg: float, az_deg: float) -> np.ndarray:
    a, z = math.radians(alt_deg), math.radians(az_deg)
    return np.array([math.sin(z) * math.cos(a), math.cos(z) * math.cos(a), math.sin(a)])


def tangent_rates(alt3, az3) -> tuple[float, float]:
    """Reference angular velocity at the middle sample, deg/s, as (azimuthal, altitude) tangent-plane
    components (docs/COORDINATES.md section 10): central difference of the unit vectors, projected
    on the local azimuth and altitude directions."""
    du = (unit_vector(alt3[2], az3[2]) - unit_vector(alt3[0], az3[0])) / (2 * RATE_STEP_S)
    alt, az = math.radians(alt3[1]), math.radians(az3[1])
    e_az = np.array([math.cos(az), -math.sin(az), 0.0])
    e_alt = np.array([-math.sin(alt) * math.sin(az), -math.sin(alt) * math.cos(az), math.cos(alt)])
    return round(math.degrees(float(du @ e_az)), 12), round(math.degrees(float(du @ e_alt)), 12)


def rate_fields(alt3, az3, alt3_refracted=None) -> dict:
    out = dict(zip(("rate_azimuthal_deg_s", "rate_altitude_deg_s"), tangent_rates(alt3, az3)))
    if alt3_refracted is not None:
        out.update(zip(("rate_azimuthal_refracted_deg_s", "rate_altitude_refracted_deg_s"),
                       tangent_rates(alt3_refracted, az3)))
    return out


def write(name: str, payload: dict) -> None:
    path = OUT / name
    path.write_text(json.dumps(payload, sort_keys=True, indent=1) + "\n", encoding="utf-8")
    print(f"wrote {path.relative_to(ROOT)}", file=sys.stderr)


class Context:
    def __init__(self, ephemeris_path: pathlib.Path, iers_dir: pathlib.Path):
        self.ephemeris_path = ephemeris_path
        self.iers_dir = iers_dir
        load = Loader(str(iers_dir))
        self.ts = load.timescale(builtin=False)  # reads finals2000A.all from iers_dir
        self.eph = Loader(str(ephemeris_path.parent))(ephemeris_path.name)
        self.spk = SPK.open(str(ephemeris_path))
        self.header = {
            "generator": "Tools/fixtures/coordinates/generate.py",
            "generatorSHA256": sha256(pathlib.Path(__file__))[:16],
            "skyfield": md.version("skyfield"),
            "erfa": md.version("pyerfa"),
            "sgp4": md.version("sgp4"),
            "ephemeris": ephemeris_path.name,
            "ephemerisSHA256": sha256(ephemeris_path),
            "iers": {
                "package": "astropy-iers-data " + md.version("astropy-iers-data"),
                "finals2000A.all": sha256(iers_dir / "finals2000A.all"),
                "Leap_Second.dat": sha256(iers_dir / "Leap_Second.dat"),
            },
            "polarMotion": "not applied (Skyfield default)",
        }

    def time(self, s: str):
        return self.ts.utc(*parse_utc(s))

    def time3(self, s: str):
        """The instant `s` and RATE_STEP_S before and after it, for central differences."""
        y, mo, d, h, mi, sec = parse_utc(s)
        return self.ts.utc(y, mo, d, h, mi, [sec - RATE_STEP_S, float(sec), sec + RATE_STEP_S])

    def scales(self, s: str) -> dict:
        """Time scales the reference used for UTC instant `s`, at full precision.

        Tests rebuild AstroTime(jdUTC: jd_utc, ttMinusUTC:, ut1MinusUTC:) from these numbers, which
        reproduces jd_tt = jd_utc + tt_minus_utc / 86400 bit for bit, so keep them unrounded.
        """
        t = self.time(s)
        d = dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)
        midnight_jd = 2440587.5 + (d.date() - dt.date(1970, 1, 1)).days
        seconds_of_day = d.hour * 3600 + d.minute * 60 + d.second
        tt_minus_utc = ((t.whole - midnight_jd) + t.tt_fraction) * 86400.0 - seconds_of_day
        return {"utc": s, "jd_utc": jd_utc_posix(s), "tt_minus_utc": round(tt_minus_utc, 6),
                "ut1_minus_utc": float(t.dut1), "delta_t": float(t.delta_t)}


def stars_input() -> list[dict]:
    def sexagesimal(text: str) -> float:
        sign = -1.0 if text.strip().startswith("-") else 1.0
        a, b, c = (abs(float(v)) for v in text.split())
        return sign * (a + b / 60 + c / 3600)

    stars = []
    for line in (HERE / "stars.csv").read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        f = line.split(",")
        stars.append({
            "id": f[0], "name": f[1],
            "ra_deg": r9(sexagesimal(f[2]) * 15), "dec_deg": r9(sexagesimal(f[3])),
            "epoch_jy": float(f[4]), "pm_ra_cosdec_mas_yr": float(f[5]), "pm_dec_mas_yr": float(f[6]),
            "parallax_mas": float(f[7]) if f[7] else None, "rv_km_s": float(f[8]) if f[8] else None,
        })
    return stars


def gen_timescales(ctx: Context) -> None:
    cases = [dict(ctx.scales(s), kind=kind_of(ctx, s)) for s in sorted(set(TIMES + EXTRA_TIMESCALE_TIMES))]
    table = []
    finals = (ctx.iers_dir / "finals2000A.all").read_text().splitlines()
    wanted = set()
    for s in TIMES[:6]:
        mjd = math.floor(jd_utc_posix(s) - 2400000.5)
        wanted.update(range(mjd - 3, mjd + 4))
    for line in finals:
        if len(line) < 68 or not line[7:15].strip() or not line[58:68].strip():
            continue
        mjd = int(float(line[7:15]))
        if mjd in wanted:
            table.append({"mjd": mjd, "ut1_minus_utc": float(line[58:68]), "flag": line[57]})
    leap = (ctx.iers_dir / "Leap_Second.dat").read_text().splitlines()
    expires = next(l for l in leap if "File expires on" in l).split("on", 1)[1].strip()
    write("timescales.json", {"header": dict(ctx.header, leapSecondFileExpires=expires),
                              "cases": cases, "ut1Table": sorted(table, key=lambda r: r["mjd"])})


def kind_of(ctx: Context, s: str) -> str:
    year = int(s[:4])
    if year < 1973:
        return "model-before-iers"
    mjd = jd_utc_posix(s) - 2400000.5
    finals = (ctx.iers_dir / "finals2000A.all").read_text().splitlines()
    for line in finals:
        if len(line) >= 68 and line[7:15].strip() and int(float(line[7:15])) == math.floor(mjd):
            return "iers-final" if line[57] == "I" else "iers-predicted"
    return "model-after-iers"


def gen_earth_orientation(ctx: Context) -> None:
    cases = []
    for s in TIMES:
        sc = ctx.scales(s)
        tt = sc["jd_utc"] + sc["tt_minus_utc"] / 86400.0
        ut1 = sc["jd_utc"] + sc["ut1_minus_utc"] / 86400.0
        dpsi, deps = erfa.nut06a(J2000, tt - J2000)
        cases.append({
            "utc": s, "jd_tt": tt, "jd_ut1": ut1,
            "era_rad": float(erfa.era00(J2000, ut1 - J2000)),
            "gmst06_rad": float(erfa.gmst06(J2000, ut1 - J2000, J2000, tt - J2000)),
            "gast06a_rad": float(erfa.gst06a(J2000, ut1 - J2000, J2000, tt - J2000)),
            "gmst82_rad": float(theta_GMST1982(ut1)[0]),
            "mean_obliquity_rad": float(erfa.obl06(J2000, tt - J2000)),
            "nutation_longitude_rad": float(dpsi), "nutation_obliquity_rad": float(deps),
            "bias_precession_matrix": erfa.pmat06(J2000, tt - J2000).tolist(),
            "bias_precession_nutation_matrix": erfa.pnm06a(J2000, tt - J2000).tolist(),
        })
    write("earth_orientation.json", {"header": dict(ctx.header, note="erfa *06/*06a = IAU 2006/2000A; jd values are the "
                                                    "fixture-pinned TT and UT1 of timescales.json"),
                                     "cases": cases})


def site_and_scales(ctx: Context, s: str) -> dict:
    return ctx.scales(s)


def gen_bodies(ctx: Context) -> None:
    """Apparent places of the test stars (stars_altaz.json) and of the Sun, Moon and planets
    (solar_system_altaz.json)."""
    stars = stars_input()
    earth = ctx.eph["earth"]
    star_cases, body_cases = [], []
    for site, (lat, lon, h) in SITES.items():
        observer = earth + wgs84.latlon(lat, lon, elevation_m=h)
        for s in TIMES:
            at = observer.at(ctx.time3(s))
            for star in stars:
                target = Star(ra_hours=star["ra_deg"] / 15, dec_degrees=star["dec_deg"],
                              ra_mas_per_year=star["pm_ra_cosdec_mas_yr"], dec_mas_per_year=star["pm_dec_mas_yr"],
                              parallax_mas=star["parallax_mas"] or 0.0, radial_km_per_s=star["rv_km_s"] or 0.0,
                              epoch=ctx.ts.tt_jd(J2000 + (star["epoch_jy"] - 2000.0) * 365.25))
                star_cases.append(altaz_case(site, s, star["id"], star["name"], at.observe(target).apparent(), None))
            for body in BODIES:
                app = at.observe(ctx.eph[SKYFIELD_BODY.get(body, body)]).apparent()
                body_cases.append(altaz_case(site, s, "body:" + body, body.capitalize(), app, app.distance().km[1]))
    header = dict(ctx.header,
                  refraction={"temperature_c": STANDARD[0], "pressure_hpa": STANDARD[1],
                              "model": "skyfield.earthlib.refract (Bennett 1982, iterated; none below -1 deg true altitude)"},
                  sites=SITES_HEADER,
                  timescales={s: ctx.scales(s) for s in TIMES},
                  note="Apparent topocentric places (light time, gravitational deflection, aberration, IAU 2006/2000A, "
                       "no polar motion).")
    for name, cases, extra in (("stars_altaz.json", star_cases, {"stars": stars, "starsNote": "ICRS astrometry at its "
                                                                  "epoch, from Tools/fixtures/coordinates/stars.csv"}),
                               ("solar_system_altaz.json", body_cases, {})):
        cases.sort(key=lambda c: (c["site"], c["utc"], c["body"]))
        write(name, {"header": dict(header, **extra), "cases": cases})


def altaz_case(site: str, s: str, body: str, name: str, app, distance_km) -> dict:
    """One alt/az case from an apparent position sampled at ctx.time3(s) (middle = the instant)."""
    alt, az, _ = app.altaz()
    alt_r, _, _ = app.altaz(temperature_C=STANDARD[0], pressure_mbar=STANDARD[1])
    return {"site": site, "utc": s, "body": body, "name": name, "az_deg": r9(az.degrees[1]),
            "alt_geometric_deg": r9(alt.degrees[1]), "alt_refracted_deg": r9(alt_r.degrees[1]),
            "distance_km": None if distance_km is None else r6(distance_km),
            **rate_fields(alt.degrees, az.degrees, alt_r.degrees)}


SATELLITES = [
    # norad, name, international designator, mean motion rev/day, eccentricity, inclination deg, bstar
    (25544, "ISS (ZARYA)", "1998-067A", 15.50103472, 0.0004893, 51.6371, 0.00018541),
    (999901, "SYNTHETIC SSO", "2026-999A", 14.79312345, 0.0011234, 97.6215, 0.00004123),
    (999902, "SYNTHETIC MOLNIYA", "2026-999B", 2.00573156, 0.7208120, 63.4189, 0.00010000),
]


def omm_for(k: int, j: int, s: str) -> tuple[dict, Satrec]:
    norad, name, intl, n, e, inc, bstar = SATELLITES[j]
    epoch = dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ") - dt.timedelta(hours=7, minutes=12, seconds=33.25)
    raan = (k * 47.3 + j * 61.0 + 12.5) % 360
    argp = 270.1 if j == 2 else (k * 61.7 + j * 33.0 + 30.2) % 360
    mean_anomaly = (k * 83.9 + j * 101.0 + 140.1) % 360
    epoch_jd = 2440587.5 + (epoch - dt.datetime(1970, 1, 1)).total_seconds() / 86400.0
    sat = Satrec()
    sat.sgp4init(WGS72, "i", norad if norad < 100000 else 99900 + j, epoch_jd - 2433281.5, bstar, 0.0, 0.0, e,
                 math.radians(argp), math.radians(inc), math.radians(mean_anomaly), n * 2 * math.pi / 1440.0,
                 math.radians(raan))
    omm = {"OBJECT_NAME": name, "OBJECT_ID": intl, "EPOCH": epoch.strftime("%Y-%m-%dT%H:%M:%S.%f"),
           "MEAN_MOTION": n, "ECCENTRICITY": e, "INCLINATION": inc, "RA_OF_ASC_NODE": round(raan, 4),
           "ARG_OF_PERICENTER": round(argp, 4), "MEAN_ANOMALY": round(mean_anomaly, 4), "EPHEMERIS_TYPE": 0,
           "CLASSIFICATION_TYPE": "U", "NORAD_CAT_ID": norad, "ELEMENT_SET_NO": 999, "REV_AT_EPOCH": 0,
           "BSTAR": bstar, "MEAN_MOTION_DOT": 0.0, "MEAN_MOTION_DDOT": 0.0}
    # Re-initialise from the rounded OMM values so the fixture and SGP4 use identical elements.
    sat = Satrec()
    sat.sgp4init(WGS72, "i", norad if norad < 100000 else 99900 + j, epoch_jd - 2433281.5, bstar, 0.0, 0.0, e,
                 math.radians(omm["ARG_OF_PERICENTER"]), math.radians(inc), math.radians(omm["MEAN_ANOMALY"]),
                 n * 2 * math.pi / 1440.0, math.radians(omm["RA_OF_ASC_NODE"]))
    return omm, sat


def gen_satellites(ctx: Context) -> None:
    cases, element_sets = [], []
    for k, s in enumerate(TIMES):
        t3 = ctx.time3(s)
        for j in range(len(SATELLITES)):
            omm, sat = omm_for(k, j, s)
            es = EarthSatellite.from_satrec(sat, ctx.ts)
            # Exactly the SGP4 calls Skyfield makes for t3 (two-part UTC Julian dates, so the instants
            # are exact rather than rounded to the 40 us resolution of a single-double JD).
            r3, v3, errors = es._position_and_velocity_TEME_km(t3)
            if any(errors):
                raise SystemExit(f"sgp4 error {errors} for {omm['OBJECT_NAME']} at {s}")
            # SGP4's velocity is not the exact derivative of its position (up to ~1 m/s for LEO), so
            # the motion tests use the central difference that the reference rates are built from.
            central = (r3[:, 2] - r3[:, 0]) / (2 * RATE_STEP_S)
            element_sets.append({"utc": s, "omm": omm, "teme_position_km": [r6(x) for x in r3[:, 1]],
                                 "teme_velocity_km_s": [round(float(x), 9) for x in v3[:, 1]],
                                 "teme_velocity_central_difference_km_s": [round(float(x), 9) for x in central]})
            for site, (lat, lon, h) in SITES.items():
                topocentric = (es - wgs84.latlon(lat, lon, elevation_m=h)).at(t3)
                alt, az, dist = topocentric.altaz()
                alt_r, _, _ = topocentric.altaz(temperature_C=STANDARD[0], pressure_mbar=STANDARD[1])
                cases.append({"site": site, "utc": s, "norad": omm["NORAD_CAT_ID"], "az_deg": r9(az.degrees[1]),
                              "alt_geometric_deg": r9(alt.degrees[1]), "alt_refracted_deg": r9(alt_r.degrees[1]),
                              "range_km": r6(dist.km[1]),
                              "range_rate_km_s": round(float(dist.km[2] - dist.km[0]) / (2 * RATE_STEP_S), 9),
                              **rate_fields(alt.degrees, az.degrees, alt_r.degrees)})
    cases.sort(key=lambda c: (c["site"], c["utc"], c["norad"]))
    write("satellites_altaz.json", {
        "header": dict(ctx.header, sites=SITES_HEADER,
                       timescales={s: ctx.scales(s) for s in TIMES},
                       note="Synthetic OMM element sets (the ISS row uses ISS-like elements, not a published set). "
                            "TEME from python-sgp4 (WGS72, improved mode) at the UTC instant; alt/az geometric (no light "
                            "time or aberration), the way Skyfield reports Earth satellites."),
        "elementSets": element_sets, "cases": cases})


# (north offset m, east offset m, height above the site m), velocity in the aircraft's own ENU (m/s)
AIRCRAFT = [(12000.0, 7000.0, 10000.0), (-55000.0, -20000.0, 1500.0), (1500.0, -1000.0, 3000.0)]
AIRCRAFT_VELOCITY_ENU = [(180.0, 150.0, 0.0), (-120.0, 200.0, 8.0), (60.0, -40.0, -5.0)]


def enu_to_itrs(lat_deg: float, lon_deg: float, v_enu) -> np.ndarray:
    """Rotate a local east-north-up vector at (lat, lon) into ITRS axes."""
    p, l = math.radians(lat_deg), math.radians(lon_deg)
    east = np.array([-math.sin(l), math.cos(l), 0.0])
    north = np.array([-math.sin(p) * math.cos(l), -math.sin(p) * math.sin(l), math.cos(p)])
    up = np.array([math.cos(p) * math.cos(l), math.cos(p) * math.sin(l), math.sin(p)])
    return v_enu[0] * east + v_enu[1] * north + v_enu[2] * up


def gen_aircraft(ctx: Context) -> None:
    s = "2026-12-10T06:00:00Z"
    t = ctx.time(s)
    cases = []
    for site, (lat, lon, h) in SITES.items():
        topos = wgs84.latlon(lat, lon, elevation_m=h)
        for i, (north, east, up) in enumerate(AIRCRAFT):
            alat = round(lat + math.degrees(north / 6371000.0), 7)
            alon = round(lon + math.degrees(east / (6371000.0 * math.cos(math.radians(lat)))), 7)
            ah = h + up
            topocentric = (wgs84.latlon(alat, alon, elevation_m=ah) - topos).at(t)
            alt, az, dist = topocentric.altaz()
            # Move the aircraft in a straight ITRS line for +-RATE_STEP_S and difference the directions.
            r0 = np.array(erfa.gd2gc(1, math.radians(alon), math.radians(alat), ah))
            v = enu_to_itrs(alat, alon, AIRCRAFT_VELOCITY_ENU[i])
            samples = []
            for dt_s in (-RATE_STEP_S, 0.0, RATE_STEP_S):
                elong, phi, height = erfa.gc2gd(1, r0 + v * dt_s)
                moved = (wgs84.latlon(math.degrees(phi), math.degrees(elong), elevation_m=height) - topos).at(t)
                a, z, d = moved.altaz()
                samples.append((a.degrees, z.degrees, d.km))
            alt3, az3, d3 = zip(*samples)
            cases.append({"site": site, "aircraft": i, "lat_deg": alat, "lon_deg": alon, "height_m": ah,
                          "velocity_enu_m_s": list(AIRCRAFT_VELOCITY_ENU[i]),
                          "az_deg": r9(az.degrees), "alt_geometric_deg": r9(alt.degrees), "range_km": r6(dist.km),
                          "range_rate_km_s": round((d3[2] - d3[0]) / (2 * RATE_STEP_S), 9),
                          **rate_fields(alt3, az3)})
    write("aircraft_altaz.json", {"header": dict(ctx.header, utc=s, sites=SITES_HEADER,
                                                 note="WGS84 heights above the ellipsoid; geometric directions"),
                                  "cases": cases})


def gen_refraction(ctx: Context) -> None:
    altitudes = [-1.0, -0.5, 0.0, 0.25, 0.5, 1.0, 2.0, 3.0, 5.0, 7.5, 10.0, 15.0, 20.0, 30.0, 45.0, 60.0, 75.0, 89.5]
    conditions = [(10.0, 1010.0), (-20.0, 1030.0), (30.0, 1000.0), (-12.0, 600.0)]
    cases = []
    for temp, pressure in conditions:
        for h in altitudes:
            cases.append({"temperature_c": temp, "pressure_hpa": pressure, "true_alt_deg": h,
                          "apparent_alt_deg": r9(skyfield_refract(np.array([h]), temp, pressure)[0]),
                          "bennett_refraction_at_apparent_deg": r9(skyfield_refraction(h, temp, pressure))})
    write("refraction.json", {"header": dict(ctx.header, model="skyfield.earthlib (Bennett 1982 with 0.28 P/(T+273))"),
                              "cases": cases})


def gen_ephemeris_vectors(ctx: Context) -> None:
    k = ctx.spk
    rng = np.random.default_rng(20261217)
    times = sorted(set([round(x, 6) for x in rng.uniform(2415021.5, 2469806.5, 40)] +
                       [round(J2000 + (jd_utc_posix(s) - J2000), 6) for s in TIMES]))
    rows = []
    for jd in times:
        emb, emb_v = k[0, 3].compute_and_differentiate(jd)
        e_rel, e_rel_v = k[3, 399].compute_and_differentiate(jd)
        m_rel, m_rel_v = k[3, 301].compute_and_differentiate(jd)
        row = {"jd_tdb": jd,
               "earth_km": [r6(x) for x in emb + e_rel],
               "earth_velocity_km_s": [round(x / 86400.0, 9) for x in emb_v + e_rel_v],
               "moon_geocentric_km": [r6(x) for x in m_rel - e_rel],
               "moon_km": [r6(x) for x in emb + m_rel],
               "sun_km": [r6(x) for x in k[0, 10].compute(jd)]}
        for name, idx in [("mercury", 1), ("venus", 2), ("mars", 4), ("jupiter", 5), ("saturn", 6),
                          ("uranus", 7), ("neptune", 8)]:
            p = k[0, idx].compute(jd)
            extra = {1: (1, 199), 2: (2, 299), 4: (4, 499)}.get(idx)
            if extra and extra in k.pairs:
                p = p + k[extra].compute(jd)
            row[name + "_km"] = [r6(x) for x in p]
        rows.append(row)
    write("ephemeris_vectors.json", {"header": dict(ctx.header, frame="ICRF", center="solar-system barycenter",
                                                    note="planets beyond Mars are system barycenters; TDB"),
                                     "cases": rows})


def gen_geodesy(ctx: Context) -> None:
    cases = []
    for lat in [-90.0, -89.9, -45.0, -33.8688, 0.0, 19.8207, 51.4769, 69.6492, 89.99, 90.0]:
        for lon in [-180.0, -104.9903, -0.0005, 0.0, 77.5, 151.2093, 179.999]:
            for h in [-100.0, 0.0, 4205.0, 11000.0, 400000.0]:
                xyz = erfa.gd2gc(1, math.radians(lon), math.radians(lat), h)
                cases.append({"lat_deg": lat, "lon_deg": lon, "height_m": h, "itrs_m": [r6(v) for v in xyz]})
    write("geodesy.json", {"header": dict(ctx.header, model="erfa.gd2gc / WGS84"), "cases": cases})


def main(argv: list[str]) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--ephemeris", type=pathlib.Path, help="JPL SPK file (default: de421.bsp from skyfield-data)")
    p.add_argument("--iers-dir", type=pathlib.Path, help="folder with finals2000A.all and Leap_Second.dat "
                   "(default: the astropy-iers-data package)")
    args = p.parse_args(argv)
    if args.ephemeris is None:
        import skyfield_data
        args.ephemeris = pathlib.Path(skyfield_data.__file__).parent / "data" / "de421.bsp"
    if args.iers_dir is None:
        import astropy_iers_data
        args.iers_dir = pathlib.Path(astropy_iers_data.__file__).parent / "data"
    OUT.mkdir(parents=True, exist_ok=True)
    ctx = Context(args.ephemeris.resolve(), args.iers_dir.resolve())
    gen_timescales(ctx)
    gen_earth_orientation(ctx)
    gen_bodies(ctx)
    gen_satellites(ctx)
    gen_aircraft(ctx)
    gen_refraction(ctx)
    gen_ephemeris_vectors(ctx)
    gen_geodesy(ctx)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
