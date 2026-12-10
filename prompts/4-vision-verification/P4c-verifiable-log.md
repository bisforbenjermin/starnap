---
id: P4c
title: Verifiable sighting log (canonical records, hash chain, signatures, Merkle, OpenTimestamps)
model: opus
effort: max
why_max: >
  Formats become permanent once anchored. Canonicalization, signature encoding, Merkle tree
  construction (second-preimage, odd leaves, domain separation) and timestamp semantics have
  well-known subtle pitfalls; a mistake cannot be fixed retroactively.
depends_on: [P1a, P1d]
guarded: true
---

# P4c: Verifiable sighting log

## Context
Read `docs/VERIFICATION.md`, `docs/PRIVACY.md`, `Sources/Verification`, ADR 0004, and the
suggested record fields in `docs/OPEN_DATABASE.md`.

## Do
1. Finalize `SightingRecord` v1 fields (include the known-objects snapshot, time-sync source and
   offset, device model, compass accuracy, FOV, track samples). Every field has units and a reason.
2. Choose and freeze the canonical encoding (RFC 8785 JCS vs deterministic CBOR). Write
   cross-language test vectors (Swift, Python, JavaScript verifiers under `Tools/verify/`).
3. Hashing with domain separation (distinct prefixes for leaves, nodes, entries). Merkle tree spec
   (RFC 6962 style) with inclusion proofs.
4. Device keys: Secure Enclave P-256, signature encoding (raw r‖s vs DER: pick one), key rotation
   and loss. Add `swift-crypto` for Linux tests (ADR for the dependency).
5. Anchoring: OpenTimestamps client (submit, upgrade, verify) behind `Anchor`; batching cadence on
   device vs backend; offline queue.
6. A standalone verifier CLI (`Tools/verify`): given an exported record bundle, check signature,
   chain, Merkle proof and anchor, and print a human-readable report.
7. **Threat review**: tampering, reordering, backdating, key theft, replay; what each layer stops.

## Acceptance
- Test vectors pass in all three languages.
- Tamper tests: any modified, dropped, reordered or backdated entry is detected.
- An end-to-end anchored sample bundle verifies with the CLI (pending → confirmed path documented).

## Hand-off (required, do this last)
1. Write the remaining implementation work as task files in `tasks/` from `tasks/_TEMPLATE.md`.
   Each task: one focused change (≤ ~300 lines of non-test code), self-contained context (link
   the exact doc sections), spec tests you have **already written as disabled tests**, an exact
   acceptance command, and a `touches:` list of files.
2. Assign `model` per `ops/EXECUTION.md#choosing-a-model`: haiku for mechanical work, sonnet for
   implementing against your tests, opus only if the task must touch a guarded path or needs judgment.
3. Run `python3 ops/check_tasks.py` to validate the queue. Do not commit `tasks/TASKS.md`; it is regenerated on main.
4. Open a PR. In its **Decision log**, list every design choice you made and the alternatives you rejected.
