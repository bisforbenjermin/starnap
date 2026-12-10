# ADR 0003: On-device identification; backend only for upstream data and community features

Status: accepted (2026-12-10)

Context: < 100 ms latency, offline use, privacy; upstream APIs (CelesTrak, OpenSky) rate-limit and block heavy clients.
Decision: all identification runs on the phone. A backend caches upstream data and hosts opt-in community features.
Consequences: the backend is a dependency for satellites (fresh data), aircraft and sightings, but never for stars/planets.
