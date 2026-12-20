# Reference fixtures for coordinates and time (P1b)

Independent truth for the numerical tests of `Sources/Ephemeris` (prompt P1b). `generate.py` computes
every value with Skyfield (MIT), ERFA (BSD-3, the C port of IAU SOFA), python-sgp4 (MIT) and
jplephem (MIT) from pinned data files, and writes JSON under `Tests/EphemerisTests/Fixtures/`, so the
Swift tests never need Python or network and never compare Starnap code with itself.

Run from this folder: `python3 -m venv .venv && . .venv/bin/activate && pip install -r
requirements.txt && python generate.py` (about 2 seconds). `make fixtures` runs only T-001's
generator in the parent folder, which writes `bodies_altaz.json` from DE440s (see its README);
T-013 folds the two into one. The output is deterministic: sorted keys, fixed rounding, sorted cases. Never hand-edit
a fixture; change the script and regenerate. Every file's `header` records the generator's SHA-256
prefix, library versions, the ephemeris file and its SHA-256, and the IERS files used.

## Data (no download from JPL or IERS needed)
- **Ephemeris**: JPL DE421 (`de421.bsp`, SHA-256 `a20a7139…deedc`) from the pinned `skyfield-data`
  wheel, because `ssd.jpl.nasa.gov` is not reachable from the build containers. ADR 0010 explains
  why DE421 is good enough for 1′ (DE421 vs DE440 differences are far below 0.1″ for the bright
  planets). With network: `python3 generate.py --ephemeris /path/to/de440s.bsp`, and rebuild
  `ephemeris.bin` from the same file with `Tools/ephemeris-builder`.
- **IERS**: `finals2000A.all` and `Leap_Second.dat` from the pinned `astropy-iers-data` package
  (or `--iers-dir`). Polar motion is not applied, matching Skyfield's default and §3 of
  `docs/COORDINATES.md`.
- **Stars**: `stars.csv` (33 named stars + 2 synthetic rows). Values are test inputs only (see the
  file's header): the generator and the tests read the same numbers.
- **Satellites**: synthetic OMM element sets, not published sets: an ISS-like LEO, a sun-synchronous
  LEO and a Molniya orbit (the last two with six-digit NORAD ids).

## Sites
| key | lat | lon (east +) | height m (WGS84) | why |
|---|---|---|---|---|
| greenwich | 51.4769 | -0.0005 | 46 | prime meridian (longitude sign) |
| mauna_kea | 19.8207 | -155.4681 | 4205 | high altitude, far west |
| sydney | -33.8688 | 151.2093 | 58 | southern hemisphere, far east |
| tromso | 69.6492 | 18.9553 | 10 | high latitude, circumpolar stars |
| quito | -0.1807 | -78.4678 | 2850 | equator |
| denver | 39.7392 | -104.9903 | 1609 | mid-latitude, west of Greenwich |

## Times (UTC)
`2000-01-01T12:00:00Z`, `2016-12-31T23:59:59Z` and `2017-01-01T00:00:01Z` (both sides of a leap
second), `2024-03-20T03:06:00Z` (equinox), `2026-06-21T12:00:00Z`, `2026-12-10T06:00:00Z`,
`2030-01-01T00:00:00Z` (after the IERS predictions), `2035-07-01T18:30:00Z` (Uranus 1° from the Sun).
`timescales.json` adds 1800–1971 (ΔT model), 2015-06-30/07-01, 2027-03-01, 2050 and 2100.

## Files
| File | Contents |
|---|---|
| `timescales.json` | TT−UTC, UT1−UTC and ΔT per instant, plus a 36-row UT1 table (finals2000A windows) |
| `earth_orientation.json` | ERA, GMST06, GAST06A, GMST82, mean obliquity, nutation, `pmat06` and `pnm06a` matrices (ERFA) |
| `stars_altaz.json` | 1,680 apparent places of the `stars.csv` stars (input astrometry in the header) |
| `solar_system_altaz.json` | 432 apparent places of the Sun, Moon and planets, with distances |
| `satellites_altaz.json` | SGP4 TEME vectors per element set and instant, and 144 topocentric places |
| `aircraft_altaz.json` | 18 aircraft (WGS84 points with an ENU velocity) seen from each site |
| `refraction.json` | Skyfield's refraction at 18 altitudes under 4 weather conditions |
| `ephemeris_vectors.json` | barycentric DE421 vectors at 48 dates, straight from the SPK file (jplephem) |
| `geodesy.json` | 350 WGS84 geodetic → ITRS conversions (ERFA `gd2gc`) |

`bodies_altaz.json` in the same folder is T-001's (parent folder's generator: Skyfield 1.49, DE440s,
Hipparcos J1991.25 stars). `IndependentGridTests` checks the Swift code against it as well.

Alt/az cases carry `az_deg`, `alt_geometric_deg`, `alt_refracted_deg` (Skyfield's refraction at
10 °C, 1010 hPa; none below −1°), and reference angular velocities `rate_azimuthal_deg_s`,
`rate_altitude_deg_s` (and `_refracted_`): central differences over ±0.05 s of the reference unit
vectors, projected on the local azimuth and altitude directions (`docs/COORDINATES.md` §10).
Satellites and aircraft add `range_km` and `range_rate_km_s`. Satellite element sets carry SGP4's
own velocity and the central difference of its positions; the tests use the latter because SGP4's
velocity is not the exact derivative of its position (≤ 1.3 m/s here).

Rules: sort cases by (site, utc, body); round angles to 9 decimals of a degree, rates to 12;
never hand-edit.
