# Open aerial-object database

Goal: Starnap sightings seed an open, continuously updated database of aerial objects:
identified (with which catalog explained them) and unidentified (with corroboration and fixes).
Prompt **P1d** decides the backend; **P4g** builds the schema, public API and exports.

## Requirements
- **Open by default**: dataset license chosen in P1d (e.g. CC BY 4.0 or ODbL). Per-field source and
  license so restricted inputs are excluded from exports automatically.
- **Verifiable**: every row links to its signed SightingRecord hash, Merkle proof and anchor.
- **Privacy-preserving**: coarse locations only; see `PRIVACY.md`.
- **Public API**: read-only queries by time, area, object kind, corroboration score; streaming of
  new clusters; bulk export (Parquet + CSV + JSON Lines) with checksums, published on a schedule.
- **Schema versioned**, with migrations and a changelog.

## Suggested record fields (from the comparable-database research)
Observer lat/lon/alt + horizontal accuracy; azimuth, elevation, compass accuracy, FOV, device model;
time-sync source and offset; snapshot of known objects near the line of sight at capture (catalog
ids, NORAD id + OMM epoch, icao24 + feed + data timestamp); identification label, confidence,
model version; a track as az/el samples over time; confirmation links with baseline distance,
triangulated position, error ellipse and method; provenance (content hash, previous hash, anchor
tx + chain, first-reporter stamp).

## Comparable databases
A comparison of existing sighting and object databases is in the project's research artifact:
https://claude.ai/artifact/UXuWwjXcpiJuJrof5jqcJk (see "Integration and schema implications").
P4g should re-read it and record in an ADR what Starnap does differently.
