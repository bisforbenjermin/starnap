---
id: T-000
title: Short imperative title
status: ready
model: sonnet
effort: high
priority: 50
depends_on: []
# reads: the ONLY files a contributor needs. verify: the exact command that proves it works.
# touches: the ONLY files it may change (the Contribution check enforces this).
reads: [docs/ARCHITECTURE.md, Sources/Module/File.swift]
verify: swift test --filter ModuleTests && make verify
touches: [Sources/Module/File.swift, Tests/ModuleTests/**]
claimed_by:
origin: P0x (the prompt that created this task)
---

## Context
Two to five sentences. Link the exact doc sections and types. A runner reads only this file plus
the links, so include everything it needs.

## Do
1. Enable the disabled spec test(s): `Tests/ModuleTests/X.swift` → `testName`.
2. Implement ... in `Sources/Module/File.swift`.

## Acceptance
- `make verify` passes.
- `swift test --filter ModuleTests` passes with the spec tests enabled.
- (Any numeric tolerance, performance number, or doc update.)

## Escalation
(Empty. A runner that stops writes the reason here and sets `status: needs-escalation`.)
