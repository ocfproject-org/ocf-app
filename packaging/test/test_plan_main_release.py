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

    def test_personal_signing_iphone_receipt_requires_exact_unique_pair(self):
        tag = f"{MOD.TAG}122"
        legacy = f"ocf-preview_{tag[1:]}_iphoneos_arm64_personal-signing.ipa"
        current = f"ocf-{tag}-iphone-arm64-personal-signing.ipa"

        def release_pair(ipa, checksum):
            row = self.release(122)
            row["assets"][0]["name"] = ipa
            row["assets"][1]["name"] = checksum
            return row

        with self.fake_git({tag: OLDER}):
            for pair in ((legacy, "SHA256SUMS-ios.txt"),
                         (legacy, "SHA256SUMS-iphone.txt"),
                         (current, f"{current}.sha256")):
                with self.subTest(pair=pair):
                    row = release_pair(*pair)
                    self.assertEqual(MOD.published_baseline(
                        NEWER, [self.release(121), row]), OLDER)
                    for index in (0, 1):
                        duplicate = release_pair(*pair)
                        duplicate["assets"].append(dict(duplicate["assets"][index]))
                        self.assertEqual(MOD.published_baseline(
                            NEWER, [self.release(121), duplicate]), MOD.ANCHOR)
                        for key, value in (("digest", None), ("state", "new")):
                            damaged = release_pair(*pair)
                            damaged["assets"][index][key] = value
                            self.assertEqual(MOD.published_baseline(
                                NEWER, [self.release(121), damaged]), MOD.ANCHOR)
            for pair in ((legacy, f"{current}.sha256"),
                         (current, "SHA256SUMS-ios.txt"),
                         (legacy.replace("iphoneos", "iphonesimulator"), "SHA256SUMS-ios.txt"),
                         (legacy.replace("arm64", "x64"), "SHA256SUMS-ios.txt"),
                         (legacy.replace("iphoneos_arm64_personal-signing",
                                         "ios_arm64_requires-signing"), "SHA256SUMS-ios.txt"),
                         (current.replace("personal-signing", "unsigned"), f"{current}.sha256")):
                with self.subTest(pair=pair):
                    self.assertEqual(MOD.published_baseline(
                        NEWER, [self.release(121), release_pair(*pair)]), MOD.ANCHOR)

    def test_published_moved_tag_does_not_silently_fall_back(self):
        with self.fake_git({f"{MOD.TAG}122": INVALID}):
            with self.assertRaisesRegex(ValueError, "tag does not match"):
                MOD.published_baseline(NEWER, [self.release(122), self.release(121)])


class PreviewAuthorityTest(unittest.TestCase):
    prior = MOD.LAST_LEGACY_COMMIT
    next_source = "1" * 40
    following = "2" * 40

    def fake_git(self, tags=None, replace_high_water=False):
        refs = {
            f"{MOD.TAG}{MOD.FLOOR}": MOD.ANCHOR,
            f"{MOD.TAG}{MOD.LAST_LEGACY_ALPHA}": self.prior,
            **(tags or {}),
        }
        middle = [f"{i:040x}" for i in range(MOD.LAST_LEGACY_ALPHA - 1, MOD.FLOOR, -1)]
        history = [self.following, self.next_source,
                   INVALID if replace_high_water else self.prior, *middle, MOD.ANCHOR]

        def invoke(command, *args):
            if command == "rev-parse":
                ref = args[0].removeprefix("refs/tags/").removesuffix("^{commit}")
                if ref not in refs:
                    raise MOD.subprocess.CalledProcessError(128, ["git", "rev-parse", ref])
                return refs[ref]
            if command == "tag":
                return "\n".join(refs)
            if command == "rev-list":
                return "\n".join(history[history.index(args[1]):])
            self.fail(f"unexpected git call: {command} {args}")

        return patch.object(MOD, "git", side_effect=invoke)

    def official_anchor(self, digest=MOD.PUBLIC_ANDROID_SHA):
        return {
            "tag_name": f"{MOD.TAG}238", "draft": False, "published_at": "published",
            "assets": [
                {"name": "ocf-preview_0.1.0-alpha.238_android_arm64.apk",
                 "state": "uploaded", "digest": f"sha256:{digest}"},
                {"name": "SHA256SUMS-android.txt", "state": "uploaded", "digest": "sha256:" + "e" * 64},
            ],
        }

    def test_historical_number_and_one_contiguous_monotonic_gap(self):
        for legacy in range(MOD.FLOOR, 239):
            self.assertEqual(MOD.assigned_alpha(legacy), legacy)
        self.assertEqual(MOD.RESERVED_PREVIEW_TAGS, {f"{MOD.TAG}{n}" for n in range(239, 245)})
        with self.fake_git({f"{MOD.TAG}245": self.next_source}):
            self.assertEqual(MOD.plan(self.prior, self.following)["build"], 238)
            self.assertEqual(MOD.plan(self.next_source, self.next_source),
                             MOD.plan(self.next_source, self.following))
            self.assertEqual(MOD.plan(self.next_source, self.following)["build"], 245)
            self.assertEqual(MOD.plan(self.following, self.following)["build"], 246)
            released = ReleaseTrainTest().release(245)
            self.assertEqual(MOD.published_baseline(self.following, [self.official_anchor(), released]),
                             self.next_source)

    def test_wrong_ancestry_or_moved_public_high_water_rejected(self):
        with self.fake_git(replace_high_water=True), self.assertRaisesRegex(ValueError, "first-parent"):
            MOD.plan(self.next_source, self.following)
        with self.fake_git({f"{MOD.TAG}238": INVALID}), self.assertRaisesRegex(ValueError, "high-water"):
            MOD.plan(self.next_source, self.following)

    def test_private_gap_and_wrong_planned_tag_are_both_rejected(self):
        cases = [{f"{MOD.TAG}{n}": self.prior} for n in range(239, 245)]
        cases += [{f"{MOD.TAG}245": INVALID}, {f"{MOD.TAG}246": self.next_source}]
        for tags in cases:
            with self.subTest(tags=tags), self.fake_git(tags), self.assertRaisesRegex(ValueError, "collision"):
                MOD.plan(self.next_source, self.following)

    def test_missing_or_tampered_public_receipt_and_private_release_rejected(self):
        with self.fake_git():
            result = MOD.plan(self.next_source, self.following)
            for rows in ([], [self.official_anchor("f" * 64)],
                         [self.official_anchor(), self.official_anchor()]):
                with self.subTest(rows=rows), self.assertRaisesRegex(ValueError, "high-water"):
                    MOD.verify_release_authority(result, rows)
            for reserved in range(239, 245):
                for draft in (False, True):
                    with (self.subTest(reserved=reserved, draft=draft),
                          self.assertRaisesRegex(ValueError, "reserved private")):
                        MOD.verify_release_authority(
                            result, [self.official_anchor(), ReleaseTrainTest().release(reserved, draft=draft)]
                        )

    def test_exact_planned_retry_allows_only_matching_source_and_artifact_versions(self):
        current = ReleaseTrainTest().release(245, draft=True)
        with self.fake_git({f"{MOD.TAG}245": self.next_source}):
            result = MOD.plan(self.next_source, self.following)
            MOD.verify_release_authority(result, [self.official_anchor(), current])
            for corrupt, error in (
                ({**current, "target_commitish": INVALID}, "conflicting source"),
                ({**current, "assets": ReleaseTrainTest().release(239)["assets"]}, "conflicting versioned"),
                ({**current, "assets": current["assets"] + current["assets"]}, "conflicting versioned"),
            ):
                with self.subTest(corrupt=corrupt), self.assertRaisesRegex(ValueError, error):
                    MOD.verify_release_authority(result, [self.official_anchor(), corrupt])
        with self.fake_git(), self.assertRaisesRegex(ValueError, "without its exact source tag"):
            MOD.verify_release_authority(result, [self.official_anchor(), current])
