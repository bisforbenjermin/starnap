# ADR 0008: Confidence is a per-claim probability; combination is P4b's

Status: accepted (2026-12-10)

Context: every label shows a confidence and every sighting record embeds the evidence behind it.
Users, reviewers and the corroboration layer need to know what a number means. The scaffold said
"calibrated probability, not a vibe" without saying of what.

Options:
1. Free-form scores per source (0–100). Easy, meaningless across sources.
2. Likelihood ratios per evidence item. Correct for Bayesian fusion, unreadable in the UI, and
   undefined for some sources (catalog matches).
3. **Each `Provenance` states one claim about its `subject`; `confidence` = P(claim true | this
   evidence alone), calibrated when `calibration` names a calibration run. `Identification.confidence`
   = P(label right | all evidence), computed by P4b with dependence modeled.**

Decision: option 3. Fields added to `Provenance`: `subject` (the id the evidence speaks about),
`calibration` (nil = uncalibrated heuristic), `residual` (angular distance to the associated
label), `license` (for open-data filtering). Rules: never multiply raw confidences; `.aiReasoning`
never raises a combined confidence (`countsTowardConfidence == false`); community reports support
existence, not identity. `Identification` gains `status` (predicted / matched / classified /
unidentified), `alternatives` and `trackID`.

Consequences: P3d writes documented per-source formulas and tags them uncalibrated until P4b's
replay calibration exists; the UI must show calibration status. Verification records (P4c) embed
these fields, so they are part of the anchored format from v1.

Decided by: Claude Opus 5.5, high effort, P1a.
