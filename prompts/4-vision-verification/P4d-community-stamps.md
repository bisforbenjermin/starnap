---
id: P4d
title: First-reporter stamps, corroboration scoring, Sybil resistance, and location privacy
model: opus
effort: max
why_max: >
  Adversarial and privacy-sensitive design. People will game "first" stamps and inflate
  corroboration with fake accounts; precise locations are needed for triangulation but are
  personal data that must never be anchored. Requires a threat model and explicit trade-offs.
depends_on: [P4c]
guarded: true
---

# P4d: Community stamps and corroboration

## Context
The user wants unidentified objects to get a **first-reporter stamp**, with **validity rising as
other users independently report them from different positions**. Read `docs/VERIFICATION.md`
(community layer), `docs/PRIVACY.md`, `Sources/Sightings`.

## Do
1. **Clustering**: when do two reports refer to the same object? Use line-of-sight geometry,
   time windows, and track shape; handle moving objects; define merge/split rules.
2. **First-reporter stamp**: earliest anchored record in a cluster; define the tie-break; bound
   claimed observation times by anchor times; what happens when a cluster is later explained by a
   catalog object (stamp stays, label changes).
3. **Corroboration score**: formula over independent reporters, maximum intersection angle /
   baseline, fit residual, time consistency, and reporter independence; frozen with test vectors.
4. **Sybil resistance** without real identity: App Attest / DeviceCheck, rate limits, key age,
   per-device caps, reputation from past reports that were later explained correctly. Quantify
   what an attacker with N fake devices can achieve.
5. **Privacy**: coarse public location grid size; how precise positions reach triangulation (e.g.
   backend-only, deleted after the fix; or commit-reveal between corroborators). Choose the most
   private design that still yields useful fixes. Update `docs/PRIVACY.md` with a threat model.
6. UI copy for stamps and scores that does not overclaim ("4 independent reports from 3 km to
   40 km apart" rather than "verified UFO").

## Acceptance
- Test vectors for clustering, stamps and scoring.
- Written threat model with mitigations and residual risks.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
