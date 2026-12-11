# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

FILE = Path(__file__).resolve().parents[1] / "plan-main-release.py"
SPEC = importlib.util.spec_from_file_location("plan_main_release", FILE)
MOD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MOD)
OLDER, NEWER, INVALID = ("a" * 40, "b" * 40, "c" * 40)


class ReleaseTrainTest(unittest.TestCase):
    def fake_git(self, tags=None, anchor=MOD.ANCHOR):
        refs = {f"{MOD.TAG}121": anchor, **(tags or {})}

        def invoke(command, *args):
            if command == "rev-parse":
                return refs[args[0].removeprefix("refs/tags/").removesuffix("^{commit}")]
            if command == "tag":
                return "\n".join(refs)
            if command == "rev-list":
                history = [NEWER, OLDER, MOD.ANCHOR] if args[1] == NEWER else [OLDER, MOD.ANCHOR]
                return "\n".join(history)
            self.fail(f"unexpected git call: {command} {args}")

        return patch.object(MOD, "git", side_effect=invoke)

    def test_merge_order_and_retry_are_stable(self):
        with self.fake_git({f"{MOD.TAG}123": NEWER}):
            self.assertEqual(MOD.plan(OLDER, NEWER), MOD.plan(OLDER, OLDER))
            self.assertEqual(MOD.plan(OLDER, NEWER)["tag"], f"{MOD.TAG}122")
            self.assertEqual(MOD.plan(NEWER, NEWER)["build"], 123)

    def test_conflicting_tags_fail_closed(self):
        for refs in ({f"{MOD.TAG}122": INVALID}, {f"{MOD.TAG}124": OLDER}):
            with self.fake_git(refs), self.assertRaisesRegex(ValueError, "collision"):
                MOD.plan(OLDER, NEWER)

    def test_reject_non_main_and_pre_anchor(self):
        with self.fake_git():
            for source in (MOD.ANCHOR, INVALID, "HEAD"):
                with self.subTest(source=source), self.assertRaises(ValueError):
                    MOD.plan(source, NEWER)

    def test_reject_changed_anchor(self):
        with self.fake_git(anchor=INVALID), self.assertRaisesRegex(ValueError, "anchor"):
            MOD.plan(OLDER, NEWER)
