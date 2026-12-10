# Verification design

Status: requirements. Prompt **P4c** (Opus, max effort) freezes formats; **P4d/P4e** add the
community layer. Guarded path. Once records are anchored publicly, format mistakes are permanent.

## Goals
- Anyone can check *why* a label was produced: which catalog version, which element set and its
  epoch, which ADS-B report and its age, which CV model, what reasoning, what confidence.
- Anyone can check a record was not altered after the fact, and existed by a certain time.
- First reports of unidentified objects are stamped fairly; corroboration is measurable.

## Layers
1. **SightingRecord** (`Sources/Verification`): observation + full provenance + environment
   (app build, catalog/model versions) + a snapshot of known objects near the line of sight at
   capture (catalog ids, NORAD id + OMM epoch, icao24 + feed + timestamp).
2. **Canonical encoding**: one byte-exact form (RFC 8785 JCS or deterministic CBOR; P4c decides)
   with cross-language test vectors (Swift + Python + JS) committed to the repo.
3. **Local hash chain**: `entryHash = H(prevHash ‖ recordHash ‖ index)`, append-only on device.
4. **Signature**: device key in the Secure Enclave (P-256), public key = pseudonymous reporter id.
5. **Batching**: Merkle tree over entry hashes; inclusion proofs stored with each record.
6. **Anchoring**: OpenTimestamps (Bitcoin) by default: free, no tokens, no wallet in the app.
   Other chains only via the `Anchor` protocol and an ADR.

## Community layer
- **Clustering**: reports are grouped when their lines of sight could intersect within stated
  uncertainty, within a time window (moving objects need tracks, not single bearings).
- **First-reporter stamp**: earliest *anchored* record in a cluster (ties broken by Merkle
  position, then hash). A record's claimed `observedAt` is bounded by its anchor time, never trusted alone.
- **Corroboration score**: increases with independent reporters (Sybil-resistant), the maximum
  intersection angle between lines of sight, and fit consistency; decreases with explained-away
  probability (a catalog object later found to match). Formula frozen with test vectors in P4d.
- **Triangulation**: least-squares intersection of rays in ECEF with per-ray angular uncertainty,
  time-aligned; output position + error ellipsoid; for multi-sample tracks, position + velocity.
  Weak geometry (near-parallel rays) returns no fix rather than a confident wrong one.

## What verification does not prove
Truth. It proves integrity, time and provenance. The UI says this plainly.
