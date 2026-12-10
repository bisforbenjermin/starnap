# Limitations (read before trusting a label)

Starnap aims for instant catalog labels plus calibrated, explained confidence for everything else.
It does **not** identify everything without doubt, and the UI must never imply that it does.

- **Compass error.** Phone magnetometers are commonly off by 5–15°, worse near metal, cars and
  buildings. Until star-alignment calibration (P2a) locks on, labels can sit visibly off target.
- **Aircraft without ADS-B** (many small planes, military, gliders) do not appear in feeds.
  Feed latency is seconds; positions are extrapolated and shown with their data age.
- **Satellites** are predicted from element sets that age; a few-day-old set can be off by
  kilometers along track. Most catalogued objects are too faint for a phone camera.
- **Daytime:** stars are labeled by computation, not seen. The app says so.
- **CV** misclassifies birds, insects, lens flares, reflections, and hot pixels. CV outputs are
  evidence with a score, never a verdict on their own.
- **Community corroboration** measures agreement between independent reports. It raises
  confidence that *something* was there and where; it does not prove what it was.
- **Blockchain anchoring** proves a record existed unaltered at a time. It does not prove the
  record is true.
