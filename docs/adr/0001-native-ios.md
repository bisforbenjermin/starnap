# ADR 0001: Native iOS (Swift, ARKit, Core Motion, Core ML)

Status: accepted (2026-12-09, user decision)

Context: the primary user is on iPhone; the core loop needs low-latency sensor fusion, camera, and on-device ML.
Decision: native Swift app, SwiftPM package for logic, XcodeGen for the app project.
Consequences: Android is out of scope for now. Pure-Swift logic modules keep a later port possible.
