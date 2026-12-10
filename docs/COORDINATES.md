# Coordinates and time

Status: skeleton. Prompt **P1b** (Opus, max effort) writes this spec and its reference fixtures.
Guarded path: only Opus-tier tasks edit this file.

## Questions P1b must answer, with fixtures for each
1. Time: UTC → TAI → TT (leap-second table), UTC → UT1 (IERS ΔUT1 source and refresh), ΔT for
   historical/future time scrub.
2. Stars: catalog epoch → proper motion (and parallax where it matters) → ICRS → GCRS
   (annual aberration, light deflection: decide if needed at our accuracy) → CIRS/true-of-date
   (precession-nutation model: IAU 2006/2000A vs a truncated series, with error budget) →
   topocentric (diurnal aberration, Earth rotation angle/GAST, polar motion: likely ignored, quantify)
   → horizontal → refraction (model, and behavior near/below the horizon).
3. Satellites: SGP4 TEME → ITRS (GMST convention required by SGP4) → topocentric ENU.
4. Aircraft: WGS84 geodetic (barometric vs geometric altitude) → ECEF → ENU.
5. Device: CoreMotion `xTrueNorthZVertical` frame and ARKit `gravityAndHeading` world frame →
   ENU; camera frame axes; interface-orientation handling. Quaternion convention (Hamilton,
   active, w-first) and composition order.
6. Error budget: each step's contribution in arcseconds vs the dominant ~5–15° compass error, so
   effort goes where it matters.

## Target accuracy
- Geometric pipeline (no sensor error): < 1 arcminute for stars and planets vs Skyfield/Astropy.
- Satellites: limited by element age; report predicted along-track error vs age.
- Displayed: dominated by heading error until P2a's calibration (e.g. star-alignment) lands.
