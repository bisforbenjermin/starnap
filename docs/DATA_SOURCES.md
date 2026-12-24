# Data sources

Status: terms checked on 2026-12-23; see the [verdicts](#verdicts), which take precedence over this table.
Attribution text is in [DATA_SOURCES_SCREEN.md](DATA_SOURCES_SCREEN.md#attribution-text).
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
| Aircraft | OpenSky Network API | **Backend proxy** | Written agreement needed for any live product | Not usable without one; see verdicts |
| Aircraft (alt) | adsb.lol / other open feeds | Backend proxy | Check (ODbL-style share-alike?) | Candidates in P1c |
| Aircraft (no) | ADS-B Exchange | n/a | Commercial license, no bulk redistribution | Do not use in the open build |
| Weather / clouds | Apple WeatherKit or Open-Meteo | Device or backend | WeatherKit: Apple terms + attribution; Open-Meteo: CC BY 4.0 | Cloud cover → limiting magnitude |
| CV model | Apache/MIT-licensed detector (e.g. YOLOX, RT-DETR impls) | Bundled Core ML | Must be permissive | **Not** Ultralytics YOLO (AGPL) |

Every value that reaches the open dataset carries its source and license per field, so
restricted data can be filtered out of exports automatically (see `OPEN_DATABASE.md`).

## Verdicts

Checked against each provider's own pages on 2026-12-23. This is an engineering reading, not legal
advice. Terms change, so check again before a source first ships.

| Source | Verdict | Key clause and terms |
|---|---|---|
| Hipparcos 1997 (CDS I/239) | **Do not bundle by default.** Local evaluation only | "distributed under the CC BY-NC 3.0 IGO licence" ([ESA](https://www.cosmos.esa.int/web/hipparcos/catalogues)); the [CDS ReadMe](https://vizier.cfa.harvard.edu/ftp/cats/I/239/ReadMe) says the same |
| Hipparcos 2007 (CDS I/311) | **Do not use yet** | The [CDS ReadMe](https://vizier.cfa.harvard.edu/ftp/cats/I/311/ReadMe) states no license. Ask ESA |
| Tycho-2 (CDS I/259) | **Do not bundle by default** | "License: CC-BY-NC-3.0 IGO" ([CDS ReadMe](https://vizier.cfa.harvard.edu/ftp/cats/I/259/ReadMe)) |
| Gaia DR3 | **Do not bundle by default** | "Gaia data are distributed under the CC BY-NC 3.0 IGO license" ([ESA](https://www.cosmos.esa.int/web/gaia-users/license)) |
| Yale Bright Star Catalogue (CDS V/50) | **Do not use yet** | The [CDS ReadMe](https://vizier.cfa.harvard.edu/ftp/cats/V/50/ReadMe) states no license |
| IAU star names | OK to bundle | "IAU-star names are free to use and not subject to copyright"; the working group's other text is normally CC BY ([WGSN](https://exopla.net/star-names/modern-iau-star-names/)) |
| Constellation lines: d3-celestial | OK to bundle, with its license text | [BSD 3-Clause](https://raw.githubusercontent.com/ofrohn/d3-celestial/master/LICENSE). Data only. The origin of the figures is not documented in the license |
| Deep-sky objects: OpenNGC | OK to bundle as a separate file | "released under CC-BY-SA-4.0" ([OpenNGC](https://github.com/mattiaverga/OpenNGC)). Adapted versions stay CC BY-SA |
| JPL planetary ephemerides | OK to bundle re-fitted coefficients | Unmodified NAIF kernels may be redistributed; a modified kernel must name whoever modified it ([NAIF rules](https://naif.jpl.nasa.gov/naif/rules.html)). Confirm for the exact file in P1b |
| IERS Bulletins A and C | OK via backend. **Terms not confirmed** | The [product page](https://www.iers.org/IERS/EN/DataProducts/EarthOrientationData/eop.html) states no license, and no terms page was found |
| CelesTrak GP | OK via backend only | "only download data once per update. For GP data, updates are once every 2 hours" ([usage policy](https://celestrak.org/usage-policy.php)). Prefer CSV. Objects numbered 100000 and up have no TLE ([formats](https://celestrak.org/NORAD/documentation/gp-data-formats.php)) |
| Space-Track GP | OK via backend only, with citation | "express blanket approval for transfer/redistribution of basic SSA data"; under 30 requests a minute and 300 an hour ([documentation](https://www.space-track.org/documentation)) |
| OpenSky | **Do not use** without a written agreement | "integration into a live product, service, or automated system ... requires a previous written agreement, even for non-profit" ([terms](https://opensky-network.org/about/terms-of-use)) |
| adsb.lol | OK via backend. **Candidate default** | "the API is available to everyone. license: ODbL 1.0"; 500 requests a day per IP without a key ([API docs](https://www.adsb.lol/docs/open-data/api/)) |
| adsb.fi | **Do not use** | "for personal, non-commercial use only" ([terms](https://github.com/adsbfi/opendata/blob/main/README.md)) |
| airplanes.live | **Do not use yet** | The site refused automated access, so its terms are unread |
| ADS-B Exchange | **Do not use** | Its low-cost API is "for personal and non-commercial use" ([data page](https://www.adsbexchange.com/data/)) |
| WeatherKit | OK on device | "you must clearly display the Apple Weather trademark ... as well as the legal link to other data sources"; 500,000 calls a month included ([Apple](https://developer.apple.com/weatherkit/)) |
| Open-Meteo | OK via backend on a paid plan | Data is [CC BY 4.0](https://open-meteo.com/en/licence), but "You may only use the free API services for non-commercial purposes" ([terms](https://open-meteo.com/en/terms)) |
| YOLOX code | OK to use | [Apache-2.0](https://github.com/Megvii-BaseDetection/YOLOX/blob/main/LICENSE). Check the training data of any published weights in P4a |
| RT-DETR code | OK to use | [Apache-2.0](https://github.com/lyuwenyu/RT-DETR/blob/main/LICENSE). Same check for weights |
| Ultralytics YOLO | **Do not use** | AGPL, excluded by `AGENTS.md` |

What this changes for later tasks:

- **P1d and P3c** planned on OpenSky. Design for adsb.lol, or get OpenSky's agreement first. ODbL
  is share-alike for databases, so keep adsb.lol rows separable from the open sightings dataset.
- **P2b** can develop against the synthetic bundle. Real star labels wait for a cleared catalogue.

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

### Evaluation of Hipparcos 1997 (2026-12-23)

Built locally from CDS I/239 with V ≤ 7.5. Nothing was bundled or committed.

- **Size**: 25,713 stars, 1.25 MB. Two builds were byte-identical.
- **Coverage gap**: 10 stars with V ≤ 7.5 have no position in the main table and are left out:
  HIP 31067, 31500, 34716, 50572, 52800, 55203, 59273, 78727, 80579 and 115125. The brightest are
  HIP 55203 (V 3.79) and HIP 78727 (V 4.16). They need another cleared source, or the app must not
  call a light unidentified at those places.
- **Names**: 351 stars get an IAU name from the 2022-04-04 list.
- **Not measured**: errors against independent references, peak memory, and query time on a phone.
