# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location(
    "notes", Path(__file__).resolve().parents[1] / "render-github-prerelease-notes.py"
)
notes = importlib.util.module_from_spec(spec)
spec.loader.exec_module(notes)


class PrivateHistoryTest(unittest.TestCase):
    def test_carries_recent_preview_without_replacing_canonical_history(self):
        current = "## 0.1.0-alpha.133\n\n- New.\n\n## 0.1.0-alpha.128\n\n- Corrected older.\n"
        previous = "## 0.1.0-alpha.131\n\n- Last preview.\n\n## 0.1.0-alpha.128\n\n- Old.\n"
        merged = notes.carry_private_history(current, previous, "0.1.0-alpha.133", "0.1.0-alpha.131")
        self.assertLess(merged.index("alpha.133"), merged.index("alpha.131"))
        self.assertLess(merged.index("alpha.131"), merged.index("alpha.128"))
        self.assertEqual(merged.count("alpha.128"), 1)
        self.assertIn("- Corrected older.", merged)
        self.assertNotIn("- Old.", merged)

    def test_rejects_wrong_or_duplicate_prior(self):
        for previous in ("## 0.1.0-alpha.128\n- Old.\n", "## 0.1.0-alpha.131\n- Old.\n" * 2):
            with self.assertRaises(ValueError):
                notes.carry_private_history("", previous, "0.1.0-alpha.133", "0.1.0-alpha.131")
