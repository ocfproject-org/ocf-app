# SPDX-License-Identifier: Apache-2.0
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from desktop_promotion import missing_assets, ownership_marker
from release_plan_receipt import frozen_plan

TAG = "v0.1.0-alpha.139"
SOURCE, ORIGINAL, LATE = ("a" * 40, "b" * 40, "c" * 40)
WIN = "ocf-preview_0.1.0-alpha.139_windows-x64.zip"
LIN = "ocf-preview_0.1.0-alpha.139_linux_amd64.deb"
DIGEST = "sha256:" + "1" * 64


def render(previous):
    fragments = "N and N+1" if previous == ORIGINAL else "N+1"
    return fragments.encode(), ("history: " + fragments).encode()


class FrozenReleasePlanTest(unittest.TestCase):
    def test_windows_first_late_linux_baseline_and_missing_asset_retry(self):
        previous, marker = frozen_plan(TAG, SOURCE, None, lambda: ORIGINAL, render)
        self.assertEqual(previous, ORIGINAL)
        self.assertNotEqual(render(ORIGINAL), render(LATE))
        body = f"Release notes\n{marker}\n{ownership_marker(SOURCE)}"
        again = frozen_plan(TAG, SOURCE, body, lambda: LATE, render)
        self.assertEqual(again, (ORIGINAL, marker))
        release = dict(tag_name=TAG, prerelease=True, body=body,
                       assets=[dict(name=WIN, digest=DIGEST, state="uploaded")])
        self.assertEqual(missing_assets(release, TAG, SOURCE, {WIN: DIGEST, LIN: DIGEST}),
                         [LIN])

    def test_stale_mismatched_duplicate_or_manual_receipts_fail_closed(self):
        _, marker = frozen_plan(TAG, SOURCE, None, lambda: ORIGINAL, render)
        for body in ("", "hand published", marker + "\n" + marker,
                     marker.replace(SOURCE, LATE), marker.replace(TAG, "v0.1.0-alpha.140")):
            with self.subTest(body=body), self.assertRaises(ValueError):
                frozen_plan(TAG, SOURCE, body, lambda: ORIGINAL, render)
        with self.assertRaisesRegex(ValueError, "no longer match"):
            frozen_plan(TAG, SOURCE, marker, lambda: ORIGINAL, lambda _prev: (b"change", b"notes"))
