# The Starnap build plan: 4 steps, 19 prompts

**[Starnap ULTRAPLAN](../ULTRAPLAN.md)** · Start here for identification quality, latency, device validation and agent handoff.

Written for **Claude Opus 5.5 at high effort** unless a prompt says otherwise. Six prompts are
flagged for **max effort** because a subtle error there is expensive: it silently corrupts every
downstream label, or it becomes permanent once anchored on a public chain.

Every prompt ends with a **Hand-off** that turns its remaining work into small, test-backed tasks
in `tasks/` for Sonnet or Haiku. That is how the plan dials down to cheaper models: Opus designs,
writes the contract and the failing tests; cheap models make the tests pass. See `ops/EXECUTION.md`.

For work on pointing, detection, fusion or labels, see the
[identification quality and latency guide](../docs/IDENTIFICATION_QUALITY.md).
It includes ambiguous replay cases and a handoff template for the next change.

## How to run a prompt

```bash
# from the repo root, in Claude Code
claude --model claude-opus-5-5 --effort high     # or --effort max where flagged
> Execute prompts/1-architecture/P1a-contracts.md
```

Or let the loop do it: P-tasks in `tasks/` carry `model: opus` and are picked up by an Opus-tier run
of the agent runner (`ops/EXECUTION.md`).

## Index

| ID | Prompt | Effort | Why max (if flagged) |
|---|---|---|---|
| **Step 1: Architecture and data sources** ||||
| P1a | [Contracts and module boundaries](1-architecture/P1a-contracts.md) | high | |
| P1b | [Coordinate frames and time scales](1-architecture/P1b-coordinates-time.md) | **max** | Every label depends on it; errors are silent, compound across ~8 transforms, and are easy to "test" against your own wrong math |
| P1c | [Data sources, licensing, catalog pipeline](1-architecture/P1c-data-sources.md) | high | |
| P1d | [Backend and open-database architecture](1-architecture/P1d-backend-open-db.md) | high | |
| **Step 2: Pointing and AR sky overlay** ||||
| P2a | [Sensor fusion and pointing calibration](2-pointing-overlay/P2a-sensor-fusion.md) | **max** | Heading error (5–15°) dominates all accuracy; frame conventions between CoreMotion, ARKit and the camera are a classic source of sign/axis bugs that look "almost right" |
| P2b | [Sky labels in view under 100 ms](2-pointing-overlay/P2b-sky-labels.md) | high | |
| P2c | [Position tests against known stars](2-pointing-overlay/P2c-position-tests.md) | high | |
| P2d | [Off-screen objects and investigation](2-pointing-overlay/P2d-offscreen-investigation.md) | high | |
| **Step 3: Live satellites and aircraft** ||||
| P3a | [Satellite elements and SGP4](3-live-movers/P3a-satellites-sgp4.md) | high | |
| P3b | [Satellite visibility and brightness](3-live-movers/P3b-satellite-visibility.md) | high | |
| P3c | [Aircraft via ADS-B](3-live-movers/P3c-aircraft-adsb.md) | high | |
| P3d | [Tap for details, confidence, data age](3-live-movers/P3d-details-confidence.md) | high | |
| **Step 4: CV, verifiable log, community, open database** ||||
| P4a | [On-device detection](4-vision-verification/P4a-cv-detection.md) | high | |
| P4b | [Association and unknown flagging](4-vision-verification/P4b-association-unknowns.md) | **max** | Decides "this blob is the ISS" vs "unidentified"; needs probabilistic gating under large pointing uncertainty and calibrated confidence. Wrong here means false UFO flags or hidden unknowns |
| P4c | [Verifiable sighting log and anchoring](4-vision-verification/P4c-verifiable-log.md) | **max** | Formats become permanent once anchored; canonicalization, signing and Merkle details have well-known subtle pitfalls |
| P4d | [First-reporter stamps, corroboration, privacy](4-vision-verification/P4d-community-stamps.md) | **max** | Adversarial design: Sybil attacks, timestamp gaming, location privacy vs triangulation precision |
| P4e | [Triangulation from multiple observers](4-vision-verification/P4e-triangulation.md) | **max** | Geometry plus uncertainty propagation, time alignment and moving targets; weak geometry must yield "no fix", not a confident wrong one |
| P4f | [Explanations and AI-reasoning evidence](4-vision-verification/P4f-explanations.md) | high | |
| P4g | [Open aerial-object database](4-vision-verification/P4g-open-database.md) | high | |

### Notes on effort
- **max** is worth its cost only where the prompt asks for design + proof (derivations, error
  budgets, adversarial analysis). Its Hand-off tasks drop back to Sonnet.
- If a max prompt's output still feels shaky, re-run its *review* section on `fable`, the
  strongest model, rather than re-running the whole prompt.
- `high` prompts with heavy web research (P1c, P1d, P4g) benefit more from fresh search than from more thinking.

## Order and dependencies

Each prompt's `depends_on` is the source of truth, and the task queue enforces it. Roughly:

1. **P1a** first. Then P1b, P1c, P1d and P4a can run in parallel.
2. **P2a** after P1b; then P2b (also needs P1c); then P2c and P2d.
3. **P3a, P3c** after P1b + P1d; P3b after P3a; P3d after P2b + P3a + P3c.
4. **P4c** after P1d; then P4d; then P4e. P4b after P4a + P3d + P2a; then P4f. P4g last.
