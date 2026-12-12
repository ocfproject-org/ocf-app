# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import base64
import sys
import unittest
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from bundled_history_snapshot import (
    MAX_BUNDLED_BYTES,
    PREFIX,
    freeze_bundled_changelog,
    replay_bundled_changelog,
)
from release_plan_receipt import frozen_plan


class BundledSnapshotTests(unittest.TestCase):
    def test_frozen_bytes_survive_a_late_older_publication(self):
        initial = "## 0.1.0-alpha.143 — public prerelease\n\n- Existing release.\n".encode()
        changed = initial + b"\n## 0.1.0-alpha.142\n\n- Late publication.\n"
        _, plan = frozen_plan("v0.1.0-alpha.143", "a" * 40, None, lambda: "b" * 40,
                              lambda _: (b"Public", initial))
        saved = freeze_bundled_changelog(initial, plan)
        body = f"Public\n\n{plan}\n{saved}\n"
        self.assertEqual(replay_bundled_changelog(body, plan), initial)
        self.assertNotEqual(replay_bundled_changelog(body, plan), changed)
        with self.assertRaisesRegex(ValueError, "frozen plan"):
            freeze_bundled_changelog(changed, plan)

    def test_fail_closed_for_duplicate_corrupt_or_expanding_snapshots(self):
        _, plan = frozen_plan("v0.1.0-alpha.143", "a" * 40, None, lambda: "b" * 40,
                              lambda _: (b"Public", b"Bundled"))
        saved = freeze_bundled_changelog(b"Bundled", plan)
        for text in (saved + "\n" + saved, f"{PREFIX} !!!! -->"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                replay_bundled_changelog(text, plan)
        payload = base64.b64encode(zlib.compress(b"x" * (MAX_BUNDLED_BYTES + 2))).decode()
        with self.assertRaisesRegex(ValueError, "oversized"):
            replay_bundled_changelog(f"{PREFIX} {payload} -->", plan)
