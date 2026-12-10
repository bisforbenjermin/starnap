# Privacy

Status: principles. Prompt **P4d** (Opus, max effort) turns these into a design with threat model.
Guarded path.

1. Location never leaves the device by default. All identification runs on-device.
2. Sharing a sighting is explicit, per sighting, and previewed.
3. Published records carry a **coarsened** location (grid size chosen in P4d). The precise location
   is only *committed* to (salted hash) so the reporter can later prove priority or precision
   without having published it.
4. Triangulation needs better than coarse positions. P4d must decide how: e.g. precise positions
   sent to the backend only for clustering and discarded after the fix, or computed with reveals
   only between corroborating reports. Document the trade-off; default to the most private option
   that still yields useful fixes.
5. Reporter identity is a device-held key, not an account. Linking sightings to a person is
   opt-in. Sybil resistance (App Attest, rate limits, reputation) must not require real identity.
6. Anchored data is permanent. Nothing personal is ever anchored on chain: only hashes.
