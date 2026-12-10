---
id: P1d
title: Backend and open aerial-object database architecture
model: opus
effort: high
depends_on: [P1a]
needs_user_decision: hosting provider and monthly budget; dataset license (CC BY 4.0 vs ODbL)
---

# P1d: Backend and open-database architecture

## Context
Read `docs/ARCHITECTURE.md` (Backend section), `docs/OPEN_DATABASE.md`, `docs/PRIVACY.md`,
`docs/VERIFICATION.md`, and the comparable-database research linked there.

## Goal
A decision record and skeleton for the small backend that (a) caches upstream satellite and
aircraft data for phones, (b) receives opt-in sightings, (c) runs clustering, stamps,
corroboration and triangulation, and (d) publishes the open aerial-object database.

## Do
1. Present 2–3 options (e.g. serverless + Postgres/PostGIS; a single small VM; a static-export
   pipeline plus a minimal ingest API) with monthly cost at 1k / 100k users, ops burden, and
   lock-in. Recommend one. **Stop and ask the user** to choose hosting and budget, and the
   dataset license, before building anything that depends on it.
2. Specify the upstream polling schedules that respect CelesTrak (≈2 h updates, IP blocking),
   Space-Track (≤ 1 GP pull/hour, one account) and the ADS-B provider's credits; per-region caching.
3. Define the phone ↔ backend API (OpenAPI), including the signed satellite bundle format and
   how the phone verifies it.
4. Define the open-dataset publishing pipeline: schema versioning, per-field license filtering,
   export formats and cadence, and how each row links to its anchored record.
5. Choose the backend language and repo layout (likely `backend/` in this repo); add CI for it.

## Acceptance
- ADR(s) written; user decision recorded in the ADR with date.
- OpenAPI spec committed; backend skeleton builds and has a health check test.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
