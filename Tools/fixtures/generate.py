"""Generate independent reference positions. Run with make fixtures."""
import csv
from datetime import datetime
import hashlib
import json
from pathlib import Path
import subprocess

import skyfield
from skyfield.api import Loader, Star, wgs84

HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parents[1] / 'Tests/EphemerisTests/Fixtures/bodies_altaz.json'
SITES = dict(greenwich=(51.4769, -0.0005, 46), mauna_kea=(19.8207, -155.4681, 4205),
             sydney=(-33.8688, 151.2093, 58), tromso=(69.6492, 18.9553, 10),
             quito=(-0.1807, -78.4678, 2850), denver=(39.7392, -104.9903, 1609))
UTC = ['2000-01-01T12:00:00Z', '2016-12-31T23:59:59Z', '2017-01-01T00:00:01Z',
       '2024-03-20T03:06:00Z', '2026-06-21T12:00:00Z', '2026-12-10T06:00:00Z',
       '2030-01-01T00:00:00Z', '2035-07-01T18:30:00Z']
AIR = dict(temperature_C=10, pressure_mbar=1010)
URL = 'https://ssd.jpl.nasa.gov/ftp/eph/planets/bsp/de440s.bsp'
SHA256 = 'c1c7feeab882263fc493a9d5a5b2ddd71b54826cdf65d8d17a76126b260a49f2'


def targets(eph):
    for name in 'Sun Moon Mercury Venus Mars Jupiter Saturn Uranus Neptune'.split():
        key = name.lower()
        yield key, name, eph[key if key in eph else key + ' barycenter']
    with (HERE / 'stars.csv').open() as stream:
        for r in csv.DictReader(line for line in stream if not line.startswith('#')):
            yield 'hip:' + r['hip'], r['name'], Star(
                ra_hours=float(r['ra_deg']) / 15, dec_degrees=float(r['dec_deg']),
                epoch=2451545.0 - 8.75 * 365.25,  # J1991.25
                parallax_mas=float(r['parallax_mas']),
                ra_mas_per_year=float(r['pmra_mas_yr']),
                dec_mas_per_year=float(r['pmdec_mas_yr']))


def main():
    load = Loader(str(HERE / '.venv'))
    path = Path(load.path_to('de440s.bsp'))
    if not path.exists():
        load.download(URL)
    if hashlib.sha256(path.read_bytes()).hexdigest() != SHA256:
        raise ValueError('Unexpected DE440s checksum')
    eph = load(str(path))
    ts = load.timescale(builtin=True)
    times = ts.from_datetimes([datetime.fromisoformat(t.replace('Z', '+00:00')) for t in UTC])
    # A Git blob ID stays stable across fixture-only commits.
    version = subprocess.check_output(['git', 'hash-object', __file__], text=True).strip()
    header = dict(generator='Tools/fixtures/generate.py@' + version, skyfield=skyfield.__version__,
                  ephemeris=path.name, timescale_data=ts.tt_jd(ts.delta_t_table[0][-1]).utc_iso()[:10],
                  refraction=dict(temperature_c=AIR['temperature_C'], pressure_hpa=AIR['pressure_mbar']))
    cases = []
    bodies = list(targets(eph))
    for site, coords in SITES.items():
        observer = (eph['earth'] + wgs84.latlon(*coords)).at(times)
        for body, name, target in bodies:
            apparent = observer.observe(target).apparent()
            alt, az, distance = apparent.altaz()
            refracted = apparent.altaz(**AIR)[0]
            for i, utc in enumerate(UTC):
                cases.append(dict(site=site, utc=utc, body=body, name=name,
                                  az_deg=round(float(az.degrees[i]), 9) % 360,
                                  alt_geometric_deg=round(float(alt.degrees[i]), 9),
                                  alt_refracted_deg=round(float(refracted.degrees[i]), 9),
                                  distance_km=None if isinstance(target, Star)
                                  else round(float(distance.km[i]), 9)))
    cases.sort(key=lambda r: (r['site'], r['utc'], r['body']))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(dict(header=header, cases=cases), indent=2, allow_nan=False) + '\n')


if __name__ == '__main__':
    main()
