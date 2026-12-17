# Ephemeris fixtures

Reference values generated offline by `Tools/fixtures/generate.py` (Skyfield 1.55, ERFA, python-sgp4,
JPL DE421, IERS data from `astropy-iers-data`), committed as JSON so the Swift tests never need
network or Python. Regenerate only with that tool (`make fixtures`); each file's header records the
generator, library versions, ephemeris and IERS files. `Tools/fixtures/README.md` lists the files,
sites and times.
