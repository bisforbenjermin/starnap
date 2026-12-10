---
id: P1c
title: Data sources, licensing, and the catalog build pipeline
model: opus
effort: high
depends_on: [P1a]
note: Needs fresh web research; terms change. Prefer more searching over more thinking.
---

# P1c: Data sources, licensing, catalog pipeline

## Context
Read `docs/DATA_SOURCES.md`, `NOTICE`, `Tools/catalog-builder/README.md`, and the comparable-
database research linked from `docs/OPEN_DATABASE.md`.

## Do
1. Verify every row of `docs/DATA_SOURCES.md` against the provider's current terms (web search,
   link the terms page, quote the key clause). Mark each: OK to bundle / OK via backend only /
   do not use. Pay special attention to: OpenSky (non-commercial, credits), CelesTrak polling
   rules and 6-digit catalog numbers, open ADS-B feeds' share-alike terms, WeatherKit attribution,
   constellation-line data provenance (not Stellarium code), CV model licenses.
2. Choose the bundled star set (e.g. Hipparcos mag ≤ 7.5 + IAU names) and a compact on-device
   format with a spatial index (HEALPix or similar). Write the format spec.
3. Implement `Tools/catalog-builder` (Python): reproducible download with checksums, build,
   and emit the bundle + a manifest (source, version, checksum, license) that the app logs as
   provenance.
4. Implement the Swift reader for that format in `Catalogs` with the frustum query.
5. Add attribution text to `NOTICE` and an in-app "Data sources" screen spec.

## Acceptance
- Every source row has a terms link and a verdict.
- `make -C Tools/catalog-builder` (or the documented command) reproduces the bundle byte-for-byte.
- Catalog query test: Polaris found near the NCP; 60° field query < 5 ms on CI.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
