---
id: P4g
title: Open aerial-object database (schema, public API, exports)
model: opus
effort: high
depends_on: [P1d, P4c, P4d, P4e]
note: Re-read the comparable-database research first; prefer fresh web search over more thinking.
---

# P4g: Open aerial-object database

## Context
The user wants Starnap sightings to **seed an up-to-date, open database of aerial objects**, and
to compare it with similar databases. Read `docs/OPEN_DATABASE.md` and the research artifact it links.

## Do
1. ADR: how Starnap's database differs from comparable ones (verifiability, sensor provenance,
   triangulation, openness); what it can interoperate with or import from.
2. Schema v1 (PostGIS or chosen store): clusters, reports (coarse), fixes, stamps, explanations,
   per-field source/license; migrations; changelog.
3. Public read API (OpenAPI): query by time/area/kind/score; cluster detail with full provenance
   chain; rate limits.
4. Bulk exports on a schedule (Parquet, CSV, JSON Lines) with checksums, a Merkle root per export,
   and the root anchored, so the whole dataset is verifiable.
5. License filtering: restricted-source fields never appear in exports (test).
6. A minimal public web page listing recent corroborated sightings (optional, can be a task).

## Acceptance
- API contract tests; export reproducibility test; license-filter test.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
