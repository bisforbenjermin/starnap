#!/usr/bin/env python3
"""Tests for build_catalog.py. No network. Run: make -C Tools/catalog-builder check"""
import contextlib
import hashlib
import io
import json
import pathlib
import struct
import tempfile
import unittest
import zlib

import build_catalog as b

FIXTURES = b.HERE.parents[1] / "Tests" / "CatalogFixtures"


def hip_line(hip, mag="1.97", ra="037.94614689", dec="+89.26413805"):
    f = [""] * 78
    f[0], f[1], f[5], f[8], f[9] = "H", str(hip), mag, ra, dec
    f[11], f[12], f[13], f[37] = "7.56", "44.22", "-11.74", "0.636"
    return "|".join(f)


class BuilderTests(unittest.TestCase):
    def test_committed_fixture_is_reproduced_byte_for_byte(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
            out = pathlib.Path(tmp)
            b.main(["synthetic", "--out", tmp, "--queries", str(out / "queries.json")])
            for name in ("stars.bin", "manifest.json", "queries.json"):
                self.assertEqual((out / name).read_bytes(), (FIXTURES / name).read_bytes(), name)

    def test_manifest_and_crc_match_the_bundle(self):
        blob = (FIXTURES / "stars.bin").read_bytes()
        manifest = json.loads((FIXTURES / "manifest.json").read_text())
        self.assertEqual(manifest["sha256"], hashlib.sha256(blob).hexdigest())
        self.assertEqual(struct.unpack_from("<I", blob, 12)[0], zlib.crc32(blob[16:]))

    def test_synthetic_ids_cannot_be_real_hipparcos_numbers(self):
        self.assertGreater(min(s.hip for s in b.synthetic_stars(500)), 120416)

    def test_encoding_does_not_depend_on_input_order(self):
        stars = b.synthetic_stars(500)
        args = ("d", "l", 1991.25, 0)
        self.assertEqual(b.encode(stars, *args), b.encode(stars[::-1], *args))

    def test_bad_input_is_rejected(self):
        for stars in ([b.Star(1, 0, 0, 1), b.Star(1, 1, 1, 1)], [b.Star(1, 360, 0, 1)], [b.Star(1, 0, 0, 40)]):
            with self.assertRaises(ValueError):
                b.encode(stars, "d", "l", 1991.25, 0)

    def test_hipparcos_rows(self):
        text = "\n".join([hip_line(11767), hip_line(2, mag="7.51"), hip_line(3, mag="7.50"),
                          hip_line(4, ra="            "), hip_line(5, mag="     ")])
        stars = b.hipparcos_stars(text, {11767: ("Polaris", "α UMi")}, 7.5)
        self.assertEqual([s.hip for s in stars], [11767, 3])
        p = stars[0]
        self.assertEqual((p.name, p.bayer, p.ra, p.dec, p.mag), ("Polaris", "α UMi", 37.94614689, 89.26413805, 1.97))
        self.assertEqual((p.pm_ra, p.pm_dec, p.parallax, p.bv), (44.22, -11.74, 7.56, 0.636))

    def test_name_rows(self):
        def row(name, rest):
            return name.ljust(18) + name.ljust(18) + rest

        text = "\n".join([
            "# comment",
            row("Achernar", "HR 472       alf   α     Eri A    _  0.45  V   7588  10144  24.428523 -57.236753 2016-06-30 "),
            row("Barnard's Star", "GJ 699   _     _     Oph _    _  9.51  V  87937      _ 269.452075   4.693391 2017-02-01"),
            row("Absolutno", "XO-5         _     _     Lyn _    _  11.95  G   _      _ 116.716506  39.094572 2019-12-17 "),
        ])
        self.assertEqual(b.parse_names(text), {7588: ("Achernar", "α Eri"), 87937: ("Barnard's Star", None)})

    def test_wrong_checksum_is_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            (pathlib.Path(tmp) / "x").write_bytes(b"tampered")
            with self.assertRaises(SystemExit):
                b.fetch({"file": "x", "url": "https://invalid.example", "sha256": "0" * 64}, pathlib.Path(tmp))

    def test_hipparcos_needs_explicit_acceptance(self):
        with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit):
                b.main(["hipparcos", "--out", tmp])


if __name__ == "__main__":
    unittest.main()
