# ADR 0004: Verifiable sighting log with optional public anchoring

Status: proposed. P4c finalizes.

Context: the user requires that identifications be auditable, with optional blockchain anchoring.
Decision (proposed): canonical records → device-signed hash chain → Merkle batches → OpenTimestamps.
Consequences: formats become permanent once anchored; changes need a schema version bump and an ADR.
