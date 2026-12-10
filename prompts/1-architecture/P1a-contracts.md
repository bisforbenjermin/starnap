---
id: P1a
title: Contracts and module boundaries
model: opus
effort: high
depends_on: []
---

# P1a: Contracts and module boundaries

## Context
Read `README.md`, `CLAUDE.md`, `docs/ARCHITECTURE.md`, `Package.swift`, and every file in
`Sources/StarnapCore`. The scaffold has placeholder types. You are turning them into the frozen
contracts every other prompt builds on.

## Goal
A reviewed, minimal set of public types and protocols in `StarnapCore` and the protocol surfaces
of each L1/L2 module, so later work (much of it by cheaper models) can proceed in parallel
without changing shared APIs.

## Do
1. Review each `StarnapCore` type against the needs of P1b–P4g (skim their prompts). Add, remove
   or rename fields now, while it is cheap. In particular decide:
   - The exact meaning of `Provenance.confidence` (calibrated probability that the label is
     correct, per source) and how multiple pieces of evidence combine (leave the math to P4b, but
     fix the semantics and the field set).
   - Stable id namespaces (`hip:`, `norad:` with 6+ digits, `icao:`, `cv:`, `sighting:`).
   - Whether `SkyCandidate` needs angular velocity (for movers and track association: likely yes).
2. Define the per-frame data flow and threading model: what runs on the frame path, what is
   async, how providers publish snapshots (actor + latest-value), and the latency budget per stage.
3. Specify the sensor-replay format (recorded CoreMotion/ARKit/location/camera intrinsics
   streams) used by tests in P2a/P2c, so they run on Linux.
4. Update `docs/ARCHITECTURE.md` to match, and add ADRs for any decision with real alternatives.
5. Keep everything compiling on Linux (`swift build && swift test`).

## Acceptance
- `make verify` passes.
- Each module's public protocol has doc comments stating units, frames and threading.
- `docs/ARCHITECTURE.md` has a latency budget table summing to < 100 ms.

## Out of scope
Implementing math, networking or UI.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
