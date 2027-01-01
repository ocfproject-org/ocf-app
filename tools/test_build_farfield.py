# SPDX-License-Identifier: Apache-2.0
"""Catalog parity tests. Set FARFIELD_SOURCE to also exercise the pinned compiler."""

import json
import os
from pathlib import Path
import struct
import tempfile
import unittest

from tools import build_farfield as sdk


class CatalogTests(unittest.TestCase):
    def test_catalog_preserves_file_choices_and_matches_dart(self):
        titles = sdk.catalog()
        self.assertEqual(len(titles), 43)
        self.assertEqual(len(set(titles.values())), len(titles))
        self.assertEqual(len(titles.keys() - sdk.LIVE_ONLY.keys()), 17)
        self.assertEqual(set(titles), set(json.loads(sdk.GAINS.read_text(encoding="utf-8"))))
        self.assertEqual(sdk.dart_catalog(titles), sdk.DART.read_text(encoding="utf-8"))
        self.assertEqual(titles["focus-11"], "Focus 11")
        self.assertIn("Closed path", titles["sam-gamma"])
        self.assertIn("Steady delta", titles["sleep-90"])

    @unittest.skipUnless(os.environ.get("FARFIELD_SOURCE"), "Set FARFIELD_SOURCE to a checkout")
    def test_stereo_gain_across_catalog(self):
        import numpy as np
        root = Path(os.environ["FARFIELD_SOURCE"]).resolve(strict=True)
        compiled = dict(sdk.plans(root, sdk.catalog()))
        sdk.build_calibration_engine(root)
        from farfield.native import BedStream

        gains = json.loads(sdk.GAINS.read_text(encoding="utf-8"))
        for key, plan in compiled.items():
            with self.subTest(key=key), BedStream(plan, seed=0) as bed:
                # Shorter than the calibration window to catch audible jumps
                # on selection. Check the raw gain before the linked guard.
                stereo = bed.read(3 * 48000) * gains[key]
                self.assertEqual(stereo.shape, (3 * 48000, 2))
                self.assertLess(np.max(np.abs(stereo)), 0.5)
                self.assertAlmostEqual(10 * np.log10(np.mean(stereo ** 2)), -24, delta=1)

    @unittest.skipUnless(os.environ.get("FARFIELD_SOURCE"), "Set FARFIELD_SOURCE to a checkout")
    def test_all_sources_compile_to_distinct_stereo_beds(self):
        root = Path(os.environ["FARFIELD_SOURCE"]).resolve(strict=True)
        compiled = dict(sdk.plans(root, sdk.catalog()))
        self.assertEqual(len(set(compiled.values())), 43)
        self.assertEqual(
            {sdk.ALIASES.get(key, key) for key in compiled},
            {path.stem for path in (root / "presets").glob("*.yaml")},
        )
        from farfield.native import compile_bed
        from farfield.session import load_session

        for key, plan in compiled.items():
            with self.subTest(key=key):
                magic, version, rate = struct.unpack_from("<4sII", plan)
                self.assertEqual((magic, version, rate), (b"FFBD", 1, 48000))
                if key not in sdk.LIVE_ONLY:
                    # Preserve the audio definitions in the original integration.
                    name = {"focus-11": "focus-11-gamma-theta-pink", "wake-beta": "wake"}.get(key, key)
                    self.assertEqual(plan, compile_bed(load_session(root / "presets" / f"{name}.yaml")))
        for key, index in (("sam-gamma", 0), ("sleep-90", 3)):
            session = load_session(root / "presets" / f"{key}.yaml")
            self.assertEqual(compiled[key], compile_bed(session, segment=index))

    @unittest.skipUnless(os.environ.get("FARFIELD_SOURCE"), "Set FARFIELD_SOURCE to a checkout")
    def test_unknown_and_missing_plans_fail_closed(self):
        root = Path(os.environ["FARFIELD_SOURCE"]).resolve(strict=True)
        titles = sdk.catalog()
        del titles["sleep-90"]
        titles["unknown"] = "Unknown"
        with self.assertRaisesRegex(ValueError, "unknown.*sleep-90"):
            list(sdk.plans(root, titles))

    @unittest.skipUnless(os.environ.get("FARFIELD_SOURCE"), "Set FARFIELD_SOURCE to a checkout")
    def test_armv7_fix_only_touches_temporary_copy(self):
        root = Path(os.environ["FARFIELD_SOURCE"]).resolve(strict=True)
        path = Path("native/fft.zig")
        original = (root / path).read_bytes()
        with tempfile.TemporaryDirectory() as work:
            sdk.armv7_sources(root, Path(work))
            self.assertIn(b"roots[@intCast(z & (roots.len - 1))]", (Path(work) / path).read_bytes())
        self.assertEqual((root / path).read_bytes(), original)


if __name__ == "__main__":
    unittest.main()
