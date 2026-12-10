# Ephemeris fixtures

Reference positions generated offline by `Tools/fixtures/` (Skyfield + JPL DE440s), committed as JSON
so Swift tests never need network or Python. Regenerate only via that tool, and record the tool
version, ephemeris file, and IERS data date in each fixture's header.
