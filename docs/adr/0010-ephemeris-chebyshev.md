# ADR 0010: Sun, Moon and planets from a compact Chebyshev re-fit of a JPL ephemeris

Status: accepted (2026-12-17)

Context: P1b needs Sun, Moon and planet positions on the phone and on Linux CI, well under the 1′
target (docs/COORDINATES.md §11), from data with a clear license, without network access on the
frame path, and in a small app download. JPL Development Ephemerides are US-government work
(public domain) and are the reference every other tool is checked against.

Options:
1. **Analytical series** (VSOP87 for planets, ELP/MPP02 or a truncated Meeus/ELP for the Moon).
   No data file, but truncated series that fit in code are good to ~1″ (planets) and several
   arcseconds (Moon); full series are 1–3 MB of coefficients anyway, and the Moon's series is
   the slow, error-prone part.
2. **Ship the JPL SPK file** (DE440s: 32 MB for 1849–2150; DE421: 17 MB). Exact, but 6–12× larger
   than needed, and an SPK/DAF reader is extra code.
3. **Re-fit a JPL ephemeris with low-degree Chebyshev polynomials** sized for our accuracy: a small
   offline tool reads the SPK, fits each body over fixed intervals, and writes one binary file
   with a JSON header (format in `Tools/ephemeris-builder/build_ephemeris.py`).
4. **Keplerian elements** (Standish's JPL approximations): kilobytes, but 10″–10′ errors.

Decision: option 3, from **DE421**, 1900-01-01 … 2050-01-01, Float64, **2.66 MB**
(`Sources/Ephemeris/Resources/ephemeris.bin`). Fit error ≤ 3 mas geocentric at each body's closest
approach (Moon 5 m, Sun 1.4 km, Jupiter 5.6 km). Bodies: Earth–Moon barycenter, geocentric Moon,
Sun, Mercury … Neptune (system barycenters beyond Mars). DE421 because DE440s could not be
downloaded in the build environment (ssd.jpl.nasa.gov blocked); DE421 comes from the pinned PyPI
package `skyfield-data` 7.0.0, verified as the genuine JPL file (SHA-256 a20a7139…deedc, NIOSPK
header of 2008-02-12). DE421 and DE440 are expected to differ by well under 0.1″ for the Sun, Moon
and bright planets and by at most a few tenths of an arcsecond for Uranus and Neptune (the least
constrained orbits) in 1900–2050, invisible next to the error budget; the DE440s rebuild (T-013)
measures it. Stars do not use this file:
`TopocentricFrame` uses a Keplerian Earth orbit for aberration and parallax (≤ 0.02″), so the
star path needs no resource.

Consequences:
- 2.66 MB in the app; the reader is a few hundred lines of Swift; evaluation is a Chebyshev
  recurrence of degree ≤ 17 per axis (microseconds).
- Positions outside 1900–2050 throw `EphemerisError.outOfRange` (time scrub beyond that shows no
  planets). A wider span costs ~18 KB per year.
- Rebuilding from DE440s (T-013) is one command plus regenerating the fixtures from the
  same file; the format records the source file and its SHA-256 in the header.
- Rejected Float32 coefficients: they halve the size, but round barycentric coordinates
  (1.5e8 km for the Earth–Moon barycenter) to ~9 km, up to 0.05″ for Venus at closest approach.
  Not worth 1.3 MB.

Decided by: Claude Opus 5.5, max effort, P1b.
