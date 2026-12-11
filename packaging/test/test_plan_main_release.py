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

    def release(self, alpha, *, draft=False, asset=True):
        tag = f"{MOD.TAG}{alpha}"
        names = ([f"ocf-preview_{tag[1:]}_linux_amd64.deb"] if asset else [])
        names.append("SHA256SUMS-linux.txt")
        return {"tag_name": tag, "draft": draft, "published_at": "published",
                "assets": [{"name": name, "state": "uploaded",
                            "digest": "sha256:" + "d" * 64} for name in names]}

    def test_newest_published_strict_ancestor_wins(self):
        with self.fake_git({f"{MOD.TAG}122": OLDER, f"{MOD.TAG}123": NEWER}):
            self.assertEqual(MOD.published_baseline(
                NEWER, [self.release(121), self.release(123), self.release(122)]
            ), OLDER)

    def test_draft_or_missing_installers_are_not_a_baseline(self):
        with self.fake_git({f"{MOD.TAG}122": OLDER}):
            for row in [self.release(122, draft=True), self.release(122, asset=False)]:
                self.assertEqual(MOD.published_baseline(
                    NEWER, [row, self.release(121)]
                ), MOD.ANCHOR)
            with self.assertRaisesRegex(ValueError, "no prior"):
                MOD.published_baseline(NEWER, [self.release(122, asset=False)])

    def test_android_only_release_is_a_baseline_but_unsigned_output_is_not(self):
        android = self.release(122)
        android["assets"][0]["name"] = "ocf-preview_0.1.0-alpha.122_android_arm64.apk"
        android["assets"][1]["name"] = "SHA256SUMS"
        with self.fake_git({f"{MOD.TAG}122": OLDER}):
            self.assertEqual(MOD.published_baseline(
                NEWER, [self.release(121), android]
            ), OLDER)
            android["assets"][0]["name"] = "ocf-preview_0.1.0-alpha.122_android_arm64-unsigned.apk"
            self.assertEqual(MOD.published_baseline(
                NEWER, [self.release(121), android]
            ), MOD.ANCHOR)

    def test_published_moved_tag_does_not_silently_fall_back(self):
        with self.fake_git({f"{MOD.TAG}122": INVALID}):
            with self.assertRaisesRegex(ValueError, "tag does not match"):
                MOD.published_baseline(NEWER, [self.release(122), self.release(121)])
