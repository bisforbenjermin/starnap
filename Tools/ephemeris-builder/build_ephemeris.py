#!/usr/bin/env python3
"""Build the compact Chebyshev ephemeris that Sources/Ephemeris ships (ADR 0010).

Re-fits JPL Development Ephemeris positions (an SPK .bsp file such as de421.bsp or de440s.bsp) with
low-degree Chebyshev polynomials sized for ~0.005 arcsec geocentric accuracy, instead of the
millimetre-level fits JPL ships. This shrinks 17-32 MB to about 2.6 MB for 150 years.

    python3 build_ephemeris.py --spk /path/to/de421.bsp --start 1900-01-01 --end 2050-01-01 \
        --out ../../Sources/Ephemeris/Resources/ephemeris.bin

Output format (little endian), version 1:
    bytes 0-7   ASCII "SNEPH001"
    bytes 8-11  UInt32: length H of the JSON header that follows
    bytes 12..  UTF-8 JSON header (see `header` below), then zero padding to a multiple of 8
    then        Float64 coefficients, body by body in header order, laid out
                [interval][axis x,y,z][coefficient 0...degree]; units km, argument TDB Julian date.
Bodies: "emb" (Earth-Moon barycenter), "sun" and the planets relative to the solar-system barycenter
(planets beyond Mars are system barycenters); "moon" is geocentric (Moon minus Earth). The Earth is
emb - moon / (1 + earthMoonMassRatio).

Determinism: fixed nodes, exactly rounded sums (math.fsum), and sorted JSON keys, so a rebuild on
the same platform reproduces the file byte for byte.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import math
import pathlib
import struct
import sys

import numpy as np
from jplephem.spk import SPK

# (name, interval days, degree). Chosen by a search over intervals and degrees (P1b) for <= ~5 mas worst-case geocentric
# error at each body's minimum distance from Earth, with modest degrees.
LAYOUT = [
    ("emb", 128, 13),
    ("moon", 16, 17),
    ("sun", 256, 16),
    ("mercury", 32, 16),
    ("venus", 128, 13),
    ("mars", 256, 14),
    ("jupiter", 2048, 13),
    ("saturn", 2048, 12),
    ("uranus", 2048, 7),
    ("neptune", 2048, 5),
]
# Minimum geocentric distance (km), to convert a position error into an angle as seen from Earth.
MIN_GEOCENTRIC_KM = {
    "emb": 3.8e7, "moon": 3.5e5, "sun": 1.47e8, "mercury": 7.7e7, "venus": 3.8e7, "mars": 5.5e7,
    "jupiter": 5.9e8, "saturn": 1.19e9, "uranus": 2.58e9, "neptune": 4.3e9,
}
BARY = {"mercury": 1, "venus": 2, "mars": 4, "jupiter": 5, "saturn": 6, "uranus": 7, "neptune": 8}
CENTER_OFFSET = {"mercury": (1, 199), "venus": (2, 299), "mars": (4, 499)}
MAS_PER_RAD = 180 / math.pi * 3600 * 1000


def jd_of(date: str) -> float:
    d = dt.date.fromisoformat(date)
    return 2440587.5 + (d - dt.date(1970, 1, 1)).days


class Source:
    def __init__(self, path: pathlib.Path):
        self.kernel = SPK.open(str(path))
        self.pairs = set(self.kernel.pairs.keys())

    def seg(self, center: int, target: int, jd: np.ndarray) -> np.ndarray:
        return self.kernel[center, target].compute(jd)

    def position(self, name: str, jd: np.ndarray) -> np.ndarray:
        if name == "emb":
            return self.seg(0, 3, jd)
        if name == "moon":
            return self.seg(3, 301, jd) - self.seg(3, 399, jd)
        if name == "sun":
            return self.seg(0, 10, jd)
        p = self.seg(0, BARY[name], jd)
        if name in CENTER_OFFSET and CENTER_OFFSET[name] in self.pairs:
            p = p + self.seg(*CENTER_OFFSET[name], jd)
        return p

    def earth_moon_mass_ratio(self) -> float:
        jd = np.array([2451545.0])
        ratio = -self.seg(3, 301, jd) / self.seg(3, 399, jd)
        return float(np.median(ratio))


def nodes(degree: int) -> np.ndarray:
    k = np.arange(degree + 1)
    return np.cos(math.pi * (k + 0.5) / (degree + 1))


def fit_interval(src: Source, name: str, a: float, length: float, degree: int) -> list[list[float]]:
    x = nodes(degree)
    values = src.position(name, a + (x + 1) / 2 * length)  # 3 x (degree+1)
    theta = np.arccos(x)
    coefficients = []
    for axis in range(3):
        row = []
        for j in range(degree + 1):
            terms = [float(values[axis][k]) * math.cos(j * float(theta[k])) for k in range(degree + 1)]
            c = 2.0 / (degree + 1) * math.fsum(terms)
            row.append(c / 2 if j == 0 else c)
        coefficients.append(row)
    return coefficients


def evaluate(coefficients: list[list[float]], x: np.ndarray) -> np.ndarray:
    c = np.array(coefficients)
    t = np.cos(np.outer(np.arange(c.shape[1]), np.arccos(x)))
    return c @ t


def build(src: Source, start: float, end: float, check_points: int) -> tuple[list, dict, dict]:
    blocks, errors, specs = [], {}, []
    rng = np.random.default_rng(20261210)
    for name, length, degree in LAYOUT:
        count = int(math.ceil((end - start) / length))
        worst = 0.0
        body = []
        for i in range(count):
            a = start + i * length
            coefficients = fit_interval(src, name, a, length, degree)
            body.append(coefficients)
            xs = rng.uniform(-1, 1, check_points)
            approx = evaluate(coefficients, xs)
            truth = src.position(name, a + (xs + 1) / 2 * length)
            worst = max(worst, float(np.abs(approx - truth).max()))
        blocks.append(body)
        errors[name] = worst
        specs.append({"name": name, "center": "earth" if name == "moon" else "ssb", "intervalDays": length,
                      "degree": degree, "intervals": count})
        print(f"{name:8s} {count:5d} x {length:4d} d, degree {degree:2d}: max error {worst * 1000:9.2f} m"
              f" = {worst / MIN_GEOCENTRIC_KM[name] * MAS_PER_RAD:6.3f} mas at closest approach", file=sys.stderr)
    return blocks, errors, {"bodies": specs}


def main(argv: list[str]) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--spk", required=True, type=pathlib.Path)
    p.add_argument("--start", default="1900-01-01")
    p.add_argument("--end", default="2050-01-01")
    p.add_argument("--out", required=True, type=pathlib.Path)
    p.add_argument("--check-points", type=int, default=24, help="random check points per interval")
    args = p.parse_args(argv)

    spk_bytes = args.spk.read_bytes()
    src = Source(args.spk)
    start, end = jd_of(args.start), jd_of(args.end)
    blocks, errors, layout = build(src, start, end, args.check_points)
    header = {
        "format": "starnap-chebyshev-ephemeris",
        "version": 1,
        "source": args.spk.name,
        "sourceSHA256": hashlib.sha256(spk_bytes).hexdigest(),
        "generator": "Tools/ephemeris-builder/build_ephemeris.py",
        "timeScale": "TDB",
        "frame": "ICRF",
        "unit": "km",
        "startJD": start,
        "endJD": end,
        "earthMoonMassRatio": src.earth_moon_mass_ratio(),
        "maxFitErrorKm": {k: float(f"{v:.6g}") for k, v in errors.items()},
        **layout,
    }
    header_bytes = json.dumps(header, sort_keys=True, separators=(",", ":")).encode()
    out = bytearray(b"SNEPH001")
    out += struct.pack("<I", len(header_bytes))
    out += header_bytes
    out += b"\0" * ((-len(out)) % 8)
    for body in blocks:
        for interval in body:
            for axis in interval:
                out += struct.pack(f"<{len(axis)}d", *axis)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes(bytes(out))
    print(f"wrote {args.out} ({len(out)} bytes, sha256 {hashlib.sha256(out).hexdigest()})", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
