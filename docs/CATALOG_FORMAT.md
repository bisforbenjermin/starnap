# Star bundle format, version 1

`Tools/catalog-builder` writes `stars.bin` and `manifest.json`. `BinaryStarCatalog` in `Catalogs`
reads the bundle at app start. Changing the layout means a new version number, a new reader and
regenerated fixtures (`make -C Tools/catalog-builder fixtures`).

All numbers are little-endian. Offsets are in bytes.

## Header (64 bytes)

| Offset | Type | Meaning |
|---|---|---|
| 0 | 8 bytes | `STARNAPC` |
| 8 | u32 | Format version, 1 |
| 12 | u32 | CRC-32 (IEEE) of every byte from offset 16 to the end |
| 16 | u32 | Star count |
| 20 | u32 | Declination zone count, 45 today |
| 24 | u32 | Cell count |
| 28 | u32 | Size of the string table |
| 32 | f64 | Epoch of the positions, Julian year (TT) |
| 40 | u32 | String offset of the dataset name, used as `Provenance.source` |
| 44 | u32 | String offset of the data license, used as `Provenance.license` |
| 48 | u32 | Flags: 1 = synthetic, 2 = non-commercial |
| 52 | 12 bytes | Zero |

The license and flags are inside the bundle so they cannot be separated from the data.

## Body, in this order

1. **Zones**: zone count + 1 u32 values. Entry *z* is the first cell of zone *z*.
2. **Cells**: cell count + 1 u32 values. Entry *c* is the first star of cell *c*.
3. **Stars**: 48 bytes each, below.
4. **Strings**: NUL-terminated UTF-8. Offset 0 is the empty string and means "none".

| Offset | Type | Field |
|---|---|---|
| 0, 8 | f64, f64 | ICRS right ascension [0, 360) and declination, degrees |
| 16, 20 | i32, i32 | Proper motion in RA (times cos dec) and in dec, 0.01 mas/yr |
| 24 | i32 | Parallax, 0.01 mas |
| 28 | i32 | Radial velocity, 0.01 km/s |
| 32, 34 | i16, i16 | V magnitude and B−V, 0.001 mag |
| 36 | u32 | Number in the `hip:` namespace |
| 40, 44 | u32, u32 | String offsets of the proper name and Bayer designation |

The smallest value of an integer type means "unknown".

## Spatial index

The sky is cut into equal-height declination zones, numbered from the south pole. Each zone is cut
into equal right-ascension cells, numbered from 0°, with fewer cells near the poles so that cell
areas stay similar. Within a cell, stars are sorted by magnitude and then number, so a query stops
at the first star that is too faint. The reader checks at load that every star is in its cell.

HEALPix was the alternative. Its cells are exactly equal in area, but it needs a much larger
implementation in both Python and Swift, and a 60° query here already takes well under the 5 ms budget.

## Manifest

`manifest.json` records the dataset, license, epoch, star count, SHA-256 of `stars.bin`, what was
changed, and for every input its URL, SHA-256, retrieval date, license, terms link and attribution.
The app logs the bundle's SHA-256 as provenance.
