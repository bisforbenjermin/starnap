---
id: P4f
title: Explanations and AI-reasoning evidence
model: opus
effort: high
depends_on: [P4b]
---

# P4f: Explanations

## Do
1. Deterministic explanation templates from evidence ("Matched NORAD 25544, 0.3° from predicted,
   elements 3 h old, sunlit, mag −3.1"). This is the default and must stand alone.
2. Optional on-device language-model layer (e.g. Apple's on-device foundation model, if available on
   the target OS) to summarize or answer "what else could this be?". Its output is logged as
   `Provenance.method = .aiReasoning` with model name/version and prompt hash, never raises
   confidence on its own, and is clearly labeled in the UI.
3. Log format so a reviewer can reproduce the explanation from the record.

## Acceptance
- Template tests per object kind; the AI layer can be disabled with no loss of function.

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
