# ADR 0005: Typed, namespaced, canonical object ids

Status: accepted (2026-12-10)

Context: every layer refers to objects: catalogs, SGP4, ADS-B, CV tracks, community clusters,
signed records. Ids end up in signed records and the open database, where two spellings of one
object (`norad:025544` vs `norad:25544`, `icao:A1B2C3` vs `icao:a1b2c3`) would split clusters and
break joins forever. CelesTrak exhausted 5-digit catalog numbers in July 2026.

Options:
1. Plain `String` with a naming convention (the scaffold). Cheap, but nothing stops a non-canonical id.
2. A Swift enum with associated values per source (`.hip(Int)`, `.norad(Int)`, ...). Type-safe, but
   its Codable shape is awkward in JSON and every new source changes the enum.
3. **A struct `SkyObjectID` = namespace enum + validated string value, encoded as `"ns:value"`.**
4. URNs or UUIDs for everything. Globally unique but unreadable, and loses the natural catalog keys.

Decision: option 3. Namespaces `hip`, `body`, `dso`, `con`, `norad`, `icao`, `cv`, `sighting`,
`record`, with canonical-form rules in `Sources/StarnapCore/Identifiers.swift` and the table in
docs/ARCHITECTURE.md. Construction validates; invalid ids are unrepresentable. NORAD numbers are
plain decimal with no digit limit below 10⁹; Alpha-5 ids are converted at ingest.

Consequences: JSON stays human-readable and joinable; ids compare correctly by value. Adding a
namespace is an Opus-tier change with an ADR. Search aliases (e.g. "M31" vs "NGC 224") are a
search concern (P2d), not extra ids.

Decided by: Claude Opus 5.5, high effort, P1a (PR "P1a: Contracts and module boundaries").
