# Identification quality and latency

Planning guide for future changes. The [live feed requirements](LIVE_FEED.md),
[architecture](ARCHITECTURE.md) and [identification contract](../Sources/StarnapCore/Identification.swift)
govern. The experiments below are proposals. No device results or calibrated thresholds are claimed.

Use the [device roadmap](DEVICE_ROADMAP.md) to select hardware, record timing evidence
and document untested conditions for each release.

## Start the next change here

Choose one failure a person could observe. Capture it in a replay with independent ground truth
before tuning. Run the same replay on the base and proposed commits. Report both the speed and
correctness change. A fast wrong name is a failure. So is a system that avoids mistakes by
hiding every difficult track.

**First experiment:** replay two crossing aircraft during a 30°/s pan. Delay one detection by
three display frames, then expire one aircraft feed. The track should follow the observed light,
avoid swapping names and explain the loss of evidence. Record the first frame where each
version diverges from truth. Repeat with the same capture times at 60 and 120 Hz.

### Reproduce the candidate checks

Run `swift test --filter CrossingReplayTests` from the repository root.
The [synthetic fixture](../Tests/FusionTests/CrossingReplayTests.swift) puts two flights on
opposite paths through true north at 0.5 s. One report expires exactly then. At both display
rates, check the historical and current candidate lists separately. A repeated stale report
must remain absent and a fresh report must restore the correct ID and evidence timestamp.

These tests exercise snapshot selection and extrapolation. The pan offset is a timing
reference only. Camera projection, track assignment, uncertainty decisions and actual
display latency still need the later replay and device tests.

## When a name would overstate the evidence

Imagine a moving light with two nearby aircraft predictions. The camera can establish motion
before it can establish identity. Keep the track internally. If the class is supported, show
“Aircraft · flight uncertain”. In details explain “Two flights fit this direction. The last
position report is 12 seconds old.” Compute the age from the actual report. If even the class
is unclear, a selected track can say “Checking motion” while the engine withholds a label.

| Evidence available | Output | What could change the decision |
|---|---|---|
| Catalog position only | `predicted` with source and age | A camera track consistent with the prediction |
| Multiple observations support a specific object | `matched` with track ID and observed direction | A competing track, stale data or contradictory motion |
| A reliable class but no unique identity | `classified` with the vision track ID | A fresh report separating the alternatives |
| Short track, missing coverage, poor pose or unresolved tie | Withhold unsupported claims. Keep a pending track internally | Better pointing, a longer track or restored coverage |
| Persistent real track with no supported explanation after checks | `unidentified` with the track ID, limitations and alternatives | A later report or independent evidence that explains it |
| Lens flare, hot pixel or duplicate detection | Suppress the spurious object | Repeated sky-relative motion independent of the camera |

Pending is an internal decision, not a fifth public status. Distinguish a missing feed from a
working feed that returned no match. Neither proves an unusual origin. Do not promote a track
just because a timeout elapsed. A general class can remain the best answer indefinitely.

For every emitted label retain nonempty provenance. Show the leading alternative and the
specific disagreement in ordinary language. Show “uncalibrated” without a percentage when the
calibration does not apply. For an unidentified track the probability concerns a real,
unexplained observation. It says nothing about what caused it. Keep observation time and
source time visible when revisiting a decision. Follow [privacy rules](PRIVACY.md) for any
recording or sharing. A status change alone must never initiate an upload.

## A decision that can be replayed

1. Locate the observation using the pose at **capture**. Compare predictions at that same
   instant. Predict the resulting track to **display** time separately. At 30°/s a 50 ms
   timing error alone can move a stationary light 1.5°. Record timestamp conversions and
   reject stale or out-of-order updates that would rewind the track.
2. Gate in a local tangent plane using directional uncertainty from pointing, detection,
   timing and source age. Test wraparound and near-zenith behavior. If covariance is invalid
   or essential inputs are missing, degrade the claim. Never translate missing error bounds
   into zero error. Keep common heading bias separate from independent measurement noise.
3. Associate tracks jointly within small groups of plausible matches. Include an explicit
   unmatched choice. Compare motion, direction, brightness and compatible classes where
   observable. Prevent two tracks from claiming one ID. Tie-breaking must be deterministic
   without manufacturing a winner. Duplicated feed data counts once.
4. Track support over elapsed capture time. A challenger must lead by a validated margin
   for at least 0.5 s before an identity switch (F10). Repeated draws of a single detection
   provide no new support. If the current evidence expires, withdraw the unsupported name
   while preserving track continuity. Apply visibility fades independently of confidence.
5. Test the gates for real motion, class, identity and unexplained status separately. Fit
   margins, minimum independent observations and maximum observation gaps on development
   sessions. Freeze them before evaluation. Avoid using a tentative match to calibrate the
   pose that then confirms that same match. AI explanations cannot raise confidence and
   community reports can support presence only.

For local test fixtures retain capture and display times, pose uncertainty, source epochs
and validity, candidate IDs, model and calibration versions, alternative scores, rejection
reasons and transitions. Include fixture version and deterministic input ordering. Keep
sensitive raw captures out of routine logs. A reviewer should be able to reproduce why the
winner changed without contacting a live feed.

## Keep the camera responsive

The binding A15 targets are 4 ms p99 overlay CPU, under 100 ms motion to photon and at most
1% late or dropped frames over 60 seconds. Stage 2 has 0.8 ms for snapshot work and stage 4
has 1.0 ms for association. T-006's 3,000-candidate median under 2 ms is a separate component
test. It cannot establish either device percentile.

- Measure capture → detection available → first track → first supported label → stable
  identity separately. Report unresolved tracks and timeouts alongside successful latencies.
  Separate queue wait from inference. A shorter render time can conceal older evidence.
- Read the latest snapshots without waiting. Reuse unchanged work, but advance positions
  and check expiry every display tick. Bound nearby candidate searches and assignment work.
  When a limit is hit, record incomplete search and withhold a definitive result.
- Keep inference, storage, networking and explanation generation off the display path.
  Drop superseded detection work. Under load reduce detection frequency, label density and
  constellation detail first. Never loosen evidence thresholds to recover frame rate.
- Measure complete frame times directly as well as stage durations. Summing separate p99s
  cannot establish end-to-end p99. Compare cold start, steady state, dense skies, offline
  operation and sustained thermal pressure on the same device and build configuration.

## Replay matrix for future pushes

| Perturbation | Assertion |
|---|---|
| Venus at dusk, ISS pass and known aircraft with clean inputs | Correct identity when supported. Venus never becomes unidentified |
| Crossing flights and a closely spaced satellite train | No identity swaps or duplicate assignments. Reordering input leaves the result unchanged |
| Coverage edge, expired report, stale orbital elements, lost network | Explain which evidence is missing. No unexplained flag from absence alone |
| Phone pan, reflection, fixed sensor pixel, bird at night | Reject artifacts and avoid attributing a specific identity from a single bright frame |
| Injected moving light with adequate coverage and no plausible match | Retain a real track, reach unidentified status and reproduce the decision from the fixture |
| Same light with degraded pointing or incomplete search | Abstain and expose the limitation. Reconsider when evidence recovers |
| Duplicate, delayed, missing and reordered detections | No fabricated dwell, time reversal or confidence gain from repeated evidence |
| Fresh report arrives after an uncertain interval | Reacquire without a jump or premature name change. Keep the earlier decision explainable |

## Evidence to attach to a change

Split calibration and evaluation by whole observation session, never adjacent frames.
Include known objects, independently adjudicated unexplained tracks and deliberately
unresolvable cases. Keep uncertain ground truth separate from confirmed negatives.

- **Identity:** wrong named tracks / named tracks, correct named tracks / eligible known
  tracks, abstention rate, identity switches per track-minute and reacquisition delay.
- **Unknowns:** false unexplained alerts per observed sky-minute, precision and recall on
  adjudicated tracks, and time to flag. Count one alert episode once. Report missed true
  unknowns alongside false alarms. Separate synthetic and field results.
- **Calibration:** reliability plots and expected calibration error by status, day/night,
  feed freshness and pointing quality. Include counts, bin boundaries and uncertainty
  intervals by session. State targets before testing. Sparse groups remain unvalidated.
- **Presentation:** report p50/p95/p99 timing, frame misses, angular error and the F8–F10
  continuity checks. At 60 Hz require still jitter ≤ 0.3 pt RMS, unexplained jumps ≤ 2 pt,
  settled pan lag ≤ 0.5° at 30°/s and at most one visibility toggle per second.

## Suggested order and handoff

1. P1b and P2a establish time, coordinate and pointing accuracy. P2c supplies independent
   replay truth. P4a can independently exercise delayed detections with a fake detector.
2. P3d exposes source age, confidence and alternatives. P4b depends on P2a, P3d and P4a.
   Start its association tests with the crossing case above, then test unknowns and recovery.
3. Before claiming a device improvement, attach a release-build trace with device, OS,
   refresh rate, thermal state and sample count. Run the task's verification command and
   `make verify`. Mark missing measurements explicitly. Use the existing queue for scope.

Copy this into the next task or PR decision log and fill in the measurements.

```text
Task and base commit:
Observed failure and fixture with independent truth:
Expected claim, fallback and evidence that would change it:
Single change and alternative rejected:
Baseline → candidate timing, error, coverage and sample sizes:
Worst remaining failure and reproduction:
Tests, device trace and unmeasured conditions:
Rollback trigger and next isolated experiment:
```
