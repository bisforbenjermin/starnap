# Reference fixtures

Independent truth for numerical tests. Generated with Skyfield (MIT) + JPL DE440s, committed as
JSON under `Tests/*/Fixtures/`, so Swift tests never need Python or network.

Run: `make fixtures`.

## Sites
| key | lat | lon (east +) | height m (WGS84) | why |
|---|---|---|---|---|
| greenwich | 51.4769 | -0.0005 | 46 | prime meridian |
| mauna_kea | 19.8207 | -155.4681 | 4205 | high altitude |
| sydney | -33.8688 | 151.2093 | 58 | southern hemisphere |
| tromso | 69.6492 | 18.9553 | 10 | high latitude, circumpolar |
| quito | -0.1807 | -78.4678 | 2850 | equator |
| denver | 39.7392 | -104.9903 | 1609 | mid-latitude, west of Greenwich |

## Times (UTC)
`2000-01-01T12:00:00Z`, `2016-12-31T23:59:59Z`, `2017-01-01T00:00:01Z` (around a leap second),
`2024-03-20T03:06:00Z` (equinox), `2026-06-21T12:00:00Z`, `2026-12-10T06:00:00Z`,
`2030-01-01T00:00:00Z`, `2035-07-01T18:30:00Z`.

## Format: `bodies_altaz.json`
```json
{
  "header": {"generator": "Tools/fixtures/generate.py@<git sha>", "skyfield": "1.x", "ephemeris": "de440s.bsp",
             "timescale_data": "<date of IERS/leap-second files>", "refraction": {"temperature_c": 10, "pressure_hpa": 1010}},
  "cases": [
    {"site": "greenwich", "utc": "2026-12-10T06:00:00Z", "body": "hip:11767", "name": "Polaris",
     "az_deg": 0.123456789, "alt_geometric_deg": 51.234567890, "alt_refracted_deg": 51.247000000,
     "distance_km": null}
  ]
}
```
Rules: sort cases by (site, utc, body); round to 9 decimals; never hand-edit.

## The other Ephemeris fixtures (`coordinates/`)
`coordinates/generate.py` (prompt P1b) writes the rest of `Tests/EphemerisTests/Fixtures/`: time
scales, Earth orientation, stars, Sun, Moon and planets with rates, satellites, aircraft,
refraction, ephemeris vectors and geodesy. It has its own pinned environment and uses JPL DE421,
because it was built where JPL was not reachable; `coordinates/README.md` explains how to run it.
T-013 folds it into this generator on DE440s. `Tests/EphemerisTests/IndependentGridTests.swift`
checks the Swift code against `bodies_altaz.json` too.
