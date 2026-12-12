# SPDX-License-Identifier: Apache-2.0
import runpy
import unittest
from pathlib import Path

resolve = runpy.run_path(str(Path(__file__).resolve().parents[1] / "apple-build-identity.py"))[
    "resolve_identity"
]


class AppleBuildIdentityTest(unittest.TestCase):
    def test_pubspec_defaults(self):
        self.assertEqual(resolve("version: 0.1.0-alpha.109+109\n"), ("0.1.0-alpha.109", "0.1.0", "109"))

    def test_rehearsal_uses_one_build(self):
        self.assertEqual(
            resolve("version: 0.1.0-alpha.109+109\n", "0.1.0-alpha.144"),
            ("0.1.0-alpha.144", "0.1.0", "144"),
        )

    def test_invalid_and_stale_versions_fail_closed(self):
        for value in ("0.1.0-alpha.0109", "0.1.0-alpha.108", "v0.1.0-alpha.144", "0.1.0-alpha.144\nbuild=1"):
            with self.subTest(value=value), self.assertRaises(ValueError):
                resolve("version: 0.1.0-alpha.109+109\n", value)

    def test_conflicting_baselines_fail_closed(self):
        for text in ("", "version: 0.1.0-alpha.109+110\n", "version: 0.1.0-alpha.109+109\n" * 2):
            with self.subTest(text=text), self.assertRaises(ValueError):
                resolve(text)
