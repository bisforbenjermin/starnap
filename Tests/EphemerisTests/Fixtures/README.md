# Ephemeris fixtures

Reference values generated offline and committed as JSON, so the Swift tests never need network
or Python. Regenerate only with the generator named in each file's header, which also records the
library versions, ephemeris and IERS files:

- `bodies_altaz.json`: T-001's `Tools/fixtures/generate.py` (Skyfield 1.49, JPL DE440s, Hipparcos
  stars), run by `make fixtures`; format in `Tools/fixtures/README.md`.
- Every other file: P1b's `Tools/fixtures/coordinates/generate.py` (Skyfield 1.55, ERFA,
  python-sgp4, JPL DE421, IERS data from `astropy-iers-data`); files, sites and times in
  `Tools/fixtures/coordinates/README.md`.
