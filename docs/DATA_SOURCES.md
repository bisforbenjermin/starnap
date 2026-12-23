# Data sources

Status: draft. Prompt **P1c** verifies every row (terms change) and adds attribution text.
Rule: a source is not used until its row is complete and its license is compatible.

| Domain | Source | Access | License / terms (verify in P1c) | Notes |
|---|---|---|---|---|
| Bright stars | Hipparcos (ESA, 2007 reduction) | Proposed offline subset | Pending exact release and redistribution review | First candidate for mag ≤ 7.5 |
| Faint stars (optional) | Gaia DR3 | Proposed subset | Pending exact release and redistribution review | Only if needed for plate solving |
| Star names | IAU WGSN list | Bundled | Check terms | Proper names |
| Constellations | Lines from an open dataset (not Stellarium code) | Bundled | Check; Stellarium code is GPL | Data only |
| Sun/Moon/planets | JPL DE440/DE441, or VSOP87/ELP-MPP02 series | Bundled coefficients | JPL: public domain (US gov) | Choose in P1b by accuracy/size |
| Earth orientation | IERS Bulletin A (ΔUT1), leap seconds | Backend bundle | Free | Refresh weekly |
| Satellites | CelesTrak GP (OMM JSON/CSV) | **Backend only** | Free; blocks IPs that over-poll; updates ~every 2 h | 6-digit NORAD ids since July 2026; OMM, not TLE |
| Satellites (alt) | Space-Track GP | **Backend only** | Account required, one per person; GP ≤ 1/hour | Fallback |
| Aircraft | OpenSky Network API | **Backend proxy** | Non-commercial; daily credit limits | Default for open-source build |
| Aircraft (alt) | adsb.lol / other open feeds | Backend proxy | Check (ODbL-style share-alike?) | Candidates in P1c |
| Aircraft (no) | ADS-B Exchange | n/a | Commercial license, no bulk redistribution | Do not use in the open build |
| Weather / clouds | Apple WeatherKit or Open-Meteo | Device or backend | WeatherKit: Apple terms + attribution; Open-Meteo: CC BY 4.0 | Cloud cover → limiting magnitude |
| CV model | Apache/MIT-licensed detector (e.g. YOLOX, RT-DETR impls) | Bundled Core ML | Must be permissive | **Not** Ultralytics YOLO (AGPL) |

Every value that reaches the open dataset carries its source and license per field, so
restricted data can be filtered out of exports automatically (see `OPEN_DATABASE.md`).

## Star catalogue release review

[ULTRAPLAN](../ULTRAPLAN.md#p1c-star-catalogue-recommendation) recommends synthetic
fixtures until a maintainer reviews the data rights. The repository's Apache-2.0
code license does not grant rights to third-party data.

- **Hipparcos 2007, Gaia DR3 and Tycho-2.** An [ESA archive rights statement](https://esdcdoi.esac.esa.int/doi/html/data/astronomy/gaia/FPR_DIB.html)
  identifies CC BY-NC 3.0 IGO as the archive's distribution license. That page describes
  a different Gaia product. Verify the specific release, file and distribution channel
  for each candidate. Do not assume that attribution or a zero-price app resolves the
  [noncommercial condition](https://creativecommons.org/licenses/by-nc/3.0/igo/legalcode.en).
- **Yale Bright Star Catalogue.** The [Debian packaging record](https://sources.debian.org/copyright/license/yale/5.0.95-3/)
  is a research lead. Permission to pass on original files may exclude conversion or
  filtering. Check the exact edition and obtain authoritative terms for the intended use.

For each input, including names and cross-matches, record the source URL, release,
checksum, review date, rights holder, terms or written grant, attribution and changes.
Confirm permission for extraction, filtering, conversion, bundling, updates and commercial
redistribution by downstream users. Keep the data notices with the bundle. If a right is
unclear, escalate before release. A separate download or license label alone cannot
resolve a missing permission.
