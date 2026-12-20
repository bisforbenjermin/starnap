# Data sources

Status: draft. Prompt **P1c** verifies every row (terms change) and adds attribution text.
Rule: a source is not used until its row is complete and its license is compatible.

| Domain | Source | Access | License / terms (verify in P1c) | Notes |
|---|---|---|---|---|
| Bright stars | Hipparcos (ESA, 2007 reduction) | Bundled, built offline | Free for use with attribution | ~118k stars; ship mag ≤ 7.5 subset |
| Faint stars (optional) | Gaia DR3 | Bundled subset | ESA Gaia terms, attribution | Only if needed for plate solving |
| Star names | IAU WGSN list | Bundled | Check terms | Proper names |
| Constellations | Lines from an open dataset (not Stellarium code) | Bundled | Check; Stellarium code is GPL | Data only |
| Sun/Moon/planets | JPL DE421 (via PyPI `skyfield-data` 7.0.0), re-fit to Chebyshev series (ADR 0010); DE440s later | Bundled `Sources/Ephemeris/Resources/ephemeris.bin` (2.66 MB) | JPL ephemerides: US-government work, public domain; `skyfield-data` package MIT | Chosen in P1b. Source file SHA-256 recorded in the file header |
| Earth orientation | IERS Bulletin A (UT1−UTC, finals2000A), Bulletin C (leap seconds) | Leap seconds bundled in code (expires 2027-06-28); UT1 rows from the backend | Freely available IERS products; attribution wording to verify in P1c | Refresh: leap seconds each Jan/Jul, UT1 weekly (docs/COORDINATES.md §13) |
| Test-only star astrometry | Approximate SIMBAD/Hipparcos values for 33 named stars (`Tools/fixtures/coordinates/stars.csv`) | Test input only, not shipped | Facts (positions); re-derived from P1c's pinned catalog later | Replaced when P1c lands |
| Test-only star astrometry (T-001) | Hipparcos Main Catalogue rows for 31 stars via HEASARC (`Tools/fixtures/stars.csv`, J1991.25) | Test input only, not shipped | Same terms as the Hipparcos row above | Feeds `bodies_altaz.json` and `IndependentGridTests` |
| Test-only ephemeris (T-001) | JPL DE440s, downloaded by `Tools/fixtures/generate.py` (SHA-256 pinned there) | Offline fixture generator only | JPL ephemerides: US-government work, public domain | Not bundled; T-013 moves the app ephemeris to it |
| Test-only references | Skyfield 1.55 (MIT), pyerfa 2.0.1.5 (BSD-3, IAU SOFA-derived), python-sgp4 2.27 (MIT), astropy-iers-data | Offline fixture generator only | Permissive | Never linked into the app |
| Satellites | CelesTrak GP (OMM JSON/CSV) | **Backend only** | Free; blocks IPs that over-poll; updates ~every 2 h | 6-digit NORAD ids since July 2026; OMM, not TLE |
| Satellites (alt) | Space-Track GP | **Backend only** | Account required, one per person; GP ≤ 1/hour | Fallback |
| Aircraft | OpenSky Network API | **Backend proxy** | Non-commercial; daily credit limits | Default for open-source build |
| Aircraft (alt) | adsb.lol / other open feeds | Backend proxy | Check (ODbL-style share-alike?) | Candidates in P1c |
| Aircraft (no) | ADS-B Exchange | n/a | Commercial license, no bulk redistribution | Do not use in the open build |
| Weather / clouds | Apple WeatherKit or Open-Meteo | Device or backend | WeatherKit: Apple terms + attribution; Open-Meteo: CC BY 4.0 | Cloud cover → limiting magnitude |
| CV model | Apache/MIT-licensed detector (e.g. YOLOX, RT-DETR impls) | Bundled Core ML | Must be permissive | **Not** Ultralytics YOLO (AGPL) |

Every value that reaches the open dataset carries its source and license per field, so
restricted data can be filtered out of exports automatically (see `OPEN_DATABASE.md`).
