#!/usr/bin/env python3
"""Build Starnap's star bundle (docs/CATALOG_FORMAT.md). Python 3.9+, standard library only.

  build_catalog.py synthetic --out DIR
  build_catalog.py hipparcos --out DIR --cache DIR --accept-noncommercial

Each command writes stars.bin and manifest.json. The same inputs always give the same bytes.
`synthetic` invents every star and is the default. `hipparcos` is for local evaluation only: its
input is CC BY-NC 3.0 IGO and is not cleared for release (docs/DATA_SOURCES.md).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import pathlib
import random
import struct
import sys
import urllib.request
import zlib
from dataclasses import dataclass
from typing import Optional

HERE = pathlib.Path(__file__).resolve().parent
MAGIC = b"STARNAPC"
VERSION = 1
HEADER = struct.Struct("<8sIIIIIIdIII12x")
STAR = struct.Struct("<ddiiiihhIII")
NONE32, NONE16 = -(2 ** 31), -(2 ** 15)
FLAG_SYNTHETIC, FLAG_NONCOMMERCIAL = 1, 2
ZONES = 45  # 4 degree declination zones


@dataclass
class Star:
    hip: int
    ra: float  # degrees, 0 <= ra < 360
    dec: float
    mag: float
    pm_ra: float = 0.0  # mas/yr, includes cos(dec)
    pm_dec: float = 0.0
    parallax: Optional[float] = None  # mas
    rv: Optional[float] = None  # km/s
    bv: Optional[float] = None
    name: Optional[str] = None
    bayer: Optional[str] = None


def scaled(value, factor, none):
    if value is None:
        return none
    result = round(value * factor)
    if not none < result < -none:
        raise ValueError(f"{value} does not fit the format")
    return result


def zone_of(dec):
    return min(ZONES - 1, int((dec + 90) / (180 / ZONES)))


def cells_in(zone):
    """Cells of roughly equal area: fewer near the poles."""
    middle = math.radians(-90 + (zone + 0.5) * 180 / ZONES)
    return max(1, round(360 * math.cos(middle) / (180 / ZONES)))


def encode(stars, dataset, license_id, epoch, flags):
    if len({s.hip for s in stars}) != len(stars):
        raise ValueError("duplicate star ids")
    strings, offsets = bytearray(b"\0"), {}

    def intern(text):
        if not text:
            return 0
        if text not in offsets:
            offsets[text] = len(strings)
            strings.extend(text.encode("utf-8") + b"\0")
        return offsets[text]

    dataset_at, license_at = intern(dataset), intern(license_id)
    zones = [0]
    for zone in range(ZONES):
        zones.append(zones[-1] + cells_in(zone))
    buckets = [[] for _ in range(zones[-1])]
    for star in stars:
        if not (0 <= star.ra < 360 and -90 <= star.dec <= 90):
            raise ValueError(f"star {star.hip}: position out of range")
        zone = zone_of(star.dec)
        count = zones[zone + 1] - zones[zone]
        buckets[zones[zone] + min(count - 1, int(star.ra / 360 * count))].append(star)

    cells, records = [0], bytearray()
    for bucket in buckets:
        # Brightest first, so a query stops at the first star that is too faint.
        for s in sorted(bucket, key=lambda s: (scaled(s.mag, 1000, NONE16), s.hip)):
            records += STAR.pack(
                s.ra, s.dec, scaled(s.pm_ra, 100, NONE32), scaled(s.pm_dec, 100, NONE32),
                scaled(s.parallax, 100, NONE32), scaled(s.rv, 100, NONE32),
                scaled(s.mag, 1000, NONE16), scaled(s.bv, 1000, NONE16),
                s.hip, intern(s.name), intern(s.bayer))
        cells.append(cells[-1] + len(bucket))

    body = struct.pack(f"<{len(zones)}I", *zones) + struct.pack(f"<{len(cells)}I", *cells) + records + strings

    def header(crc):
        return HEADER.pack(MAGIC, VERSION, crc, len(stars), ZONES, zones[-1], len(strings), epoch,
                           dataset_at, license_at, flags)

    return header(zlib.crc32(header(0)[16:] + body)) + body


# --- synthetic -----------------------------------------------------------------------------------

def synthetic_stars(count=26000, seed=20261223):
    """Invented stars. Ids start at 900001; real Hipparcos numbers end at 120416."""
    base = 900000
    stars = [
        Star(base + 1, 37.95, 89.26, 1.98, 44.48, -11.85, 7.54, -16.4, 0.636, "Testaris Borealis", "α Tst"),
        Star(base + 2, 0.0, 90.0, 5.0, name="Exact North"),
        Star(base + 3, 0.0, -90.0, 5.0, name="Exact South"),
        Star(base + 4, 0.0, 0.0, 3.0, name="Seam East"),
        Star(base + 5, 359.99999999, 0.0, 3.0, name="Seam West"),
        Star(base + 6, 180.0, 10.0, 4.0, -798.58, 10328.12, 548.31, -110.51, 1.57, "Swift Runner"),
        Star(base + 7, 180.0, -10.0, 6.0, name="Limit Exact"),
        Star(base + 8, 180.1, -10.0, 5.999, name="Limit Inside"),
        Star(base + 9, 180.2, -10.0, 6.001, name="Limit Outside"),
        Star(base + 10, 101.28, -16.72, -1.44, -546.01, -1223.08, 379.21, -5.5, 0.009, "Brightest", "β Tst"),
    ]
    rng = random.Random(seed)
    while len(stars) < count:
        ra = round(rng.random() * 360, 8) % 360
        dec = round(math.degrees(math.asin(2 * rng.random() - 1)), 8)
        # Star counts grow about threefold per magnitude.
        mag = round(max(-1.0, 7.5 + math.log(1 - rng.random()) / math.log(3)), 2)
        pm_ra, pm_dec = round(rng.random() * 200 - 100, 2), round(rng.random() * 200 - 100, 2)
        parallax = round(rng.random() * 30, 2) if rng.random() < 0.9 else None
        bv = round(rng.random() * 2 - 0.3, 3) if rng.random() < 0.9 else None
        stars.append(Star(base + len(stars) + 1, ra, dec, mag, pm_ra, pm_dec, parallax, None, bv))
    return stars


def separation(ra1, dec1, ra2, dec2):
    """Haversine, degrees. Deliberately not the Swift reader's method, so it can check it."""
    ra1, dec1, ra2, dec2 = map(math.radians, (ra1, dec1, ra2, dec2))
    h = math.sin((dec2 - dec1) / 2) ** 2 + math.cos(dec1) * math.cos(dec2) * math.sin((ra2 - ra1) / 2) ** 2
    return math.degrees(2 * math.asin(min(1.0, math.sqrt(h))))


QUERIES = [  # ra, dec, radius, magnitude limit
    (0, 90, 1, 7.6), (0, 90, 12, 6.5), (123, 88, 5, 7), (0, -90, 3, 7.6), (200, -86, 9, 7),
    (0, 0, 0.01, 7.6), (0, 0, 8, 6.5), (359.9, 20, 6, 7), (0.1, -35, 6, 7), (180, -10, 0.5, 6),
    (101.28, -16.72, 30, 5), (270, 45, 30, 5), (270, 61, 30, 5), (45, 0, 90, 3), (45, 10, 120, 3),
    (10, 10, 180, 2.5), (77, 33, 0, 7.6),
]


def expected_queries(stars):
    return [{"ra": ra, "dec": dec, "radius": radius, "limit": limit,
             "hip": sorted(s.hip for s in stars if s.mag < limit and separation(ra, dec, s.ra, s.dec) <= radius)}
            for ra, dec, radius, limit in QUERIES]


# --- hipparcos -----------------------------------------------------------------------------------

def fetch(source, cache):
    """Return the pinned file's bytes, downloading it once. Never accepts a wrong checksum."""
    path = cache / source["file"]
    if not path.exists():
        cache.mkdir(parents=True, exist_ok=True)
        partial = path.with_suffix(".partial")
        print(f"downloading {source['url']}", file=sys.stderr)
        with urllib.request.urlopen(source["url"], timeout=60) as response, open(partial, "wb") as out:
            while chunk := response.read(1 << 20):
                out.write(chunk)
        partial.rename(path)
    data = path.read_bytes()
    actual = hashlib.sha256(data).hexdigest()
    if actual != source["sha256"]:
        raise SystemExit(f"{path}: SHA-256 is {actual}, expected {source['sha256']}")
    return data


def parse_names(text):
    """IAU Catalog of Star Names: {hip: (name, designation)}. Names can contain spaces."""
    names = {}
    for line in text.splitlines():
        if not line.strip() or line[0] in "#$":
            continue
        # After the two 18-character name columns and the designation, fields hold no spaces.
        fields = line[36:].split()
        date = next((i for i, f in enumerate(fields) if len(f) == 10 and f[4] == "-" == f[7]), None)
        if date is None or date < 10:
            raise ValueError(f"unreadable name row: {line!r}")
        greek, constellation = fields[date - 10], fields[date - 9]
        hip = fields[date - 4]
        if hip.isdigit():
            bayer = f"{greek} {constellation}" if greek != "_" else None
            names.setdefault(int(hip), (line[18:36].strip(), bayer))
    return names


def hipparcos_stars(catalog, names, limit):
    def number(field):
        return float(field) if field.strip() else None

    stars = []
    for line in catalog.splitlines():
        f = line.split("|")
        mag, ra, dec = number(f[5]), number(f[8]), number(f[9])
        if mag is None or mag > limit or ra is None or dec is None:
            continue  # no V magnitude, too faint, or no astrometric solution
        hip = int(f[1])
        name, bayer = names.get(hip, (None, None))
        stars.append(Star(hip, ra, dec, mag, number(f[12]) or 0.0, number(f[13]) or 0.0, number(f[11]),
                          None, number(f[37]), name, bayer))
    return stars


# --- output --------------------------------------------------------------------------------------

def write(out, blob, dataset, license_id, epoch, count, sources, changes):
    out.mkdir(parents=True, exist_ok=True)
    (out / "stars.bin").write_bytes(blob)
    manifest = {
        "formatVersion": VERSION, "dataset": dataset, "license": license_id, "epochJulianYear": epoch,
        "starCount": count, "file": "stars.bin", "bytes": len(blob),
        "sha256": hashlib.sha256(blob).hexdigest(), "changes": changes, "sources": sources,
    }
    text = json.dumps(manifest, indent=2, sort_keys=True, ensure_ascii=False) + "\n"
    (out / "manifest.json").write_text(text, encoding="utf-8")
    print(f"{out / 'stars.bin'}: {count} stars, {len(blob)} bytes, sha256 {manifest['sha256']}")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("dataset", choices=["synthetic", "hipparcos"])
    parser.add_argument("--out", type=pathlib.Path, required=True)
    parser.add_argument("--cache", type=pathlib.Path, default=HERE / ".cache")
    parser.add_argument("--limit", type=float, default=7.5, help="faintest V magnitude kept")
    parser.add_argument("--queries", type=pathlib.Path, help="synthetic: also write expected query results")
    parser.add_argument("--accept-noncommercial", action="store_true")
    args = parser.parse_args(argv)

    if args.dataset == "synthetic":
        stars = synthetic_stars()
        blob = encode(stars, "synthetic-v1", "CC0-1.0", 1991.25, FLAG_SYNTHETIC)
        write(args.out, blob, "synthetic-v1", "CC0-1.0", 1991.25, len(stars), [],
              "Invented stars for tests. Not a map of the real sky.")
        if args.queries:
            rows = ",\n".join(json.dumps(q) for q in expected_queries(stars))
            args.queries.write_text(f"[\n{rows}\n]\n")
        return
    if not args.accept_noncommercial:
        parser.error("Hipparcos is CC BY-NC 3.0 IGO and not cleared for release. For local evaluation only, "
                     "pass --accept-noncommercial. See docs/DATA_SOURCES.md.")
    sources = json.loads((HERE / "sources.json").read_text(encoding="utf-8"))
    catalog = fetch(sources["hipparcos"], args.cache).decode("ascii")
    names = parse_names(fetch(sources["names"], args.cache).decode("utf-8"))
    stars = hipparcos_stars(catalog, names, args.limit)
    license_id = "LicenseRef-CC-BY-NC-3.0-IGO"
    blob = encode(stars, "hipparcos-1997", license_id, 1991.25, FLAG_NONCOMMERCIAL)
    write(args.out, blob, "hipparcos-1997", license_id, 1991.25, len(stars),
          [sources["hipparcos"], sources["names"]],
          f"Kept stars with V <= {args.limit} and an astrometric solution; added IAU names; re-encoded.")


if __name__ == "__main__":
    main()
