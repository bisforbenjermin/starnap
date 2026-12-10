# Catalog builder

Offline, reproducible pipeline that turns public star catalogs into the compact bundle the app
ships. Owned by prompt P1c, which chooses the format and spatial index.

Requirements (P1c will fill in):
- Downloads pinned by URL + SHA-256; no manual steps.
- Output: `Data/generated/stars.bin` (git-ignored) + `Data/generated/manifest.json` with source,
  version, checksum and license per input. The app logs the manifest checksum as provenance.
- Deterministic: building twice gives identical bytes.
