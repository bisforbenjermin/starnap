# Starnap development and device validation plan

**Goal:** keep the sky view responsive while giving the most specific answer the evidence
supports. Make it possible to reproduce a wrong label on another machine without collecting
someone's private sky recording.

This is a proposed work sequence. The [queue](../tasks/TASKS.md) owns dependencies and
[Live feed](LIVE_FEED.md) owns performance requirements. Device coverage below is a test
plan. No hardware qualification is implied. Update this document when the app target,
sensor requirements, supported orientations or release process changes.

## First useful milestone

Follow one bright, independently located star through a pan, a rotation and a pause.
The label should return to the same sky direction. Remove reliable heading and check
that the app explains the loss of precision. Restore heading and measure recovery.
This isolates coordinate and timing errors before introducing moving objects or inference.

| Work | Deliverable | Evidence before moving on |
|---|---|---|
| P1b → P2a | Coordinate transforms, timestamps and pointing uncertainty | Independent reference directions, clock offset tests and replayed heading disturbances |
| P1c alongside P1b | Reproducible catalog with versioned provenance | Same inputs reproduce the manifest. Missing or incompatible data has a visible fallback |
| P2b → P2c and P2d | Live overlay, field protocol and accessible search | Compare predicted and observed positions. Check orientation changes, navigation and off-screen targets |
| P1d, then P3a and P3c with P1b | Cached satellite and aircraft predictions | Resolve licensing and hosting decisions first. Replay out-of-order reports, coverage gaps and expiry |
| P3b and P3d | Visibility, source age and alternatives | A predicted satellite can be below the visibility limit. Details distinguish the two claims |
| P4a alongside pointing | Capture-time detections on a background worker | Fake detector on Linux, then measured inference and missed detections on the reference phone |
| P4b after P2a, P3d and P4a | Stable association with an unmatched option | Crossings, false alerts, withheld identities and recovery pass the [quality guide](IDENTIFICATION_QUALITY.md) |
| P4c–P4g | Optional sighting workflows, independent review and explanations | Review consent, provenance and [privacy](PRIVACY.md) separately. Keep local identification usable offline |

Check the actual prerequisite list before starting each row. A row can group tasks with
different dependencies. Do not expand a task's file scope to make a change fit.

## Compatibility and test coverage

The [app specification](../project.yml) targets iOS 18, requires ARKit, gyroscope,
magnetometer and location services, and declares portrait and both landscape orientations.
[StarnapKit](../Package.swift) declares iOS 18 and macOS 15. The macOS package build
does not establish support for a Mac camera app. Verify tablet eligibility, layout and
sensor behavior before advertising tablet support. Other OS ports need their own adapters.

| Proposed test lane | Run | Failure to look for |
|---|---|---|
| Linux Swift package | Deterministic replay and data format tests | Apple framework leaks, order dependence, timestamp precision changes |
| macOS and iOS simulator | Package tests, app build, layout and permission UI | Build failures, clipped text, wrong focus order. Simulator results cannot certify sensors |
| Oldest eligible phone available on minimum supported OS | Cold launch, offline start, dense sky, memory pressure | Unbounded caches, thermal stalls, assumptions about camera capabilities |
| A15 reference phone at 60 Hz | Release build and repeatable 60 s pacing runs | Tail latency, lag, jitter and dropped frames against the binding targets |
| Eligible high-refresh phone | Same capture stream at 60 and 120 Hz, then changing cadence | Counting display frames as fresh observations, accelerated dwell or stale prediction |
| Small and large displays, including eligible tablets under evaluation | Rotate both ways, change text size, open details, use VoiceOver | Unsafe insets, inaccessible controls, wrong camera crop or displaced hit targets |
| New OS or camera generation | Repeat the baseline on the same hardware where possible | Changed intrinsics, stabilization, orientation mapping or time conversion |

Record the actual refresh intervals. If 120 Hz was requested but never observed, mark
that run untested at 120 Hz. Cover the minimum OS and latest available OS separately.
Report gaps by hardware and OS. An average across devices can hide an unusable device.

## Reproduce a device run

1. Record the Git commit, build configuration, OS build, device model, active lens,
   image dimensions, crop, orientation, refresh trace, power mode, thermal state and
   catalog/model/calibration versions. Use a session alias instead of a hardware identifier.
2. Use a release build without a debugger for pacing. Compare base and candidate on the
   same phone with the same input and settings. Alternate their order across at least
   three paired runs. Separate cold starts from warm runs. Keep slow runs in the report.
3. Run 60 seconds per condition. Use 15 seconds still, 15 seconds panning at 30°/s,
   15 seconds reversing and stopping, and 15 seconds with details open. Repeat with a
   dense sky and an interrupted feed. Separately exercise sustained load until thermal
   state changes or a declared time limit is reached. Record that limit and outcome.
4. Measure capture, pose, association, projection and submission on a common monotonic
   timeline. Document conversion to UTC for source age. Count late or missed display
   opportunities once each using observed display deadlines. Report both numerator and
   denominator. Keep the complete overlay duration as its own measurement.
5. Use an independent optical reference for motion-to-photon claims. Record a known
   physical rotation and the display response together, then report the observed delay,
   recording cadence and timing uncertainty. A render submission timestamp alone cannot
   measure the time at which the display changed.
6. On the same sequence report time to first track, first supported name, losses and
   reacquisition. Count unresolved tracks. Compare with independently annotated truth.
   Keep synthetic, simulator and physical measurements in separate tables.

## What the user should experience when something fails

| Condition | Proposed response | Recovery check |
|---|---|---|
| Camera permission denied or revoked | Explain the missing input and offer catalog search when available | Resume once, with fresh frames and no duplicate capture session |
| Location or heading unavailable | Withhold unsupported directional claims and explain which input is missing | Rebuild the pose from fresh samples before restoring the overlay |
| App suspended, device rotated or lens changed | Discard incompatible image coordinates and stale pose history | Verify a known target at the center and all four edges in each orientation |
| Aircraft source unavailable | Show source age and retain a supported class if possible | A delayed duplicate cannot revive an expired identity |
| Two lights cross | Keep both hypotheses. Use a class or explain uncertainty if identity is ambiguous | Reacquire using fresh motion evidence without swapping names |
| Thermal or memory pressure | Reduce detection cadence and optional labels first. Bound queues and caches | Recover progressively and count missed observations during pressure |
| Reduced motion, large type or screen reader | Keep text legible, provide a stable focused summary and avoid color-only confidence | Preserve selection across refreshes without speaking every frame |

A missing observation is not evidence that an object disappeared. Keep elapsed time,
independent observations and displayed frames separate. When the screen refreshes twice
per camera sample, the second draw adds no identity evidence.

## Maintenance and release decisions

- **Each change:** reproduce the original issue, add a focused regression, run the task
  command and `make verify`. Check the actual lint result separately. Keep the portable
  logic in Swift and isolate Apple adapters as described in [AGENTS.md](../AGENTS.md).
- **When inputs change:** keep a previous-version [sensor log](SENSOR_LOG.md) fixture.
  Verify reading old data, explicit rejection of unsupported versions, and recovery from
  interrupted catalog updates. Retain the last validated catalog until a replacement passes.
  Re-evaluate calibration after changes to lenses, preprocessing, source or detector.
- **Before a support claim:** attach evidence for the exact device and OS combination.
  If a lane is unavailable, state the gap. Show the slowest run and the largest accuracy
  regression separately. A speed gain cannot justify a new false identity.
- **When a regression appears:** isolate the first failing commit with the same replay.
  Revert the affected behavior or use the last validated data version. Repeat the failing
  lane and one unaffected control. Keep the failing example in the regression suite.
- **When sharing results:** attach aggregate measurements and synthetic reproductions.
  Exclude raw camera frames, precise locations, personal identifiers and unreviewed logs.

### Copy into the release review

| Device / OS / actual Hz | Base → candidate | Evidence or reason untested |
|---|---|---|
| Overlay p99, late frames / opportunities, optical latency | — | — |
| Pointing error, pan lag, still jitter, largest jump | — | — |
| Wrong names / named tracks, named coverage, identity switches | — | — |
| False unexplained alerts / sky-minute, missed injected tracks | — | — |
| Thermal behavior, peak memory, battery change over measured duration | — | — |
| Permission recovery, rotation, accessibility, offline behavior | — | — |

Record the release decision, owner, unresolved risks, next test and rollback condition.
A blank cell means unmeasured. It never means zero.
