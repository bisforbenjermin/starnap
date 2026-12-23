# Catalog builder

Turns star catalogs into the compact bundle described in
[docs/CATALOG_FORMAT.md](../../docs/CATALOG_FORMAT.md). It needs Python 3.9 or later and no packages.

| Command (from the repository root) | Does |
|---|---|
| `make -C Tools/catalog-builder` | Builds 26,000 invented stars into `Data/generated/synthetic/` |
| `make -C Tools/catalog-builder check` | Tests the builder, and that the committed fixture is reproduced byte for byte |
| `make -C Tools/catalog-builder fixtures` | Rewrites `Tests/CatalogFixtures/` after a format change |
| `make -C Tools/catalog-builder hipparcos-evaluation` | Builds real stars into `Data/generated/hipparcos/`, for local evaluation only |

Synthetic stars are for tests. Their ids start at `hip:900001`, above every real Hipparcos number.

**The Hipparcos build is not cleared for release.** Its input is CC BY-NC 3.0 IGO. The output is
git-ignored and flagged non-commercial, and nothing builds it by default. See the
[release review](../../docs/DATA_SOURCES.md#star-catalogue-release-review).

Downloads are pinned by SHA-256 in `sources.json` and kept in `.cache/`. A file that does not match is
refused. If a source publishes a new version, review its terms again before changing the checksum.

To add another catalog, write a function that returns `Star` values and add its input to
`sources.json`. Do not put another catalog's numbers in the `hip:` namespace.
