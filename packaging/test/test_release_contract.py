#!/usr/bin/env python3
"""Local-only fixture for exact source/ABI boundaries; no build/sign/upload."""
import importlib.util
import unittest
from pathlib import Path

KIT = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("existing", KIT / "test_plan_main_release.py")
existing = importlib.util.module_from_spec(spec)
spec.loader.exec_module(existing)
MOD = existing.MOD

PLATFORMS = {
    "android-direct": ("android", "arm64-v8a", "org.ocfproject.ocf.preview"),
    "android-play": ("android", "bundle", "org.ocfproject.ocf"),
    "linux-direct": ("linux", "x64", "ocf-preview"),
    "windows-direct": ("windows", "x64", "ocf_preview.exe"),
    "ios-personal-signing": ("iphoneos", "arm64", "org.ocfproject.ocf.preview"),
}


def read_candidate(expected, got, test_paths=()):
    # Check source before trusting match on label, ABI or artifact hash. Use
    # resolved post-checkout build commit, not scheduling/run GitHub head SHA.
    if got["build_source"] != expected["build_source"]:
        raise ValueError("wrong runtime source")
    if got["test_source"] != got["build_source"]:
        if not test_paths or any(not p.startswith("test/") or not p.endswith("_test.dart")
                                 or ".." in Path(p).parts for p in test_paths):
            raise ValueError("test replay has non-test drift")
    for field in ("channel", "version", "native_code", "artifact_sha"):
        if got[field] != expected[field]:
            raise ValueError(f"wrong {field}")
    channel = expected["channel"]
    if (got["platform"], got["architecture"], got["identity"]) != PLATFORMS[channel]:
        raise ValueError("wrong installed binary identity or ABI")
    if got["locale_channel"] != expected["locale_channel"]:
        raise ValueError("wrong locale activation policy")
    if channel == "android-play" and got["locale_channel"] != "ordinary-english":
        raise ValueError("provisional locale can never be a Play substitute")


class ExactReceipt(unittest.TestCase):
    def setUp(self):
        self.candidate = dict(build_source="a" * 40, test_source="a" * 40,
                              platform="android", architecture="arm64-v8a",
                              identity="org.ocfproject.ocf.preview", version="0.1.0-alpha.240",
                              native_code=2240, channel="android-direct",
                              artifact_sha="b" * 64, locale_channel="ordinary-english")

    def test_test_commit_is_not_candidate_commit(self):
        tested = {**self.candidate, "test_source": "c" * 40}
        read_candidate(self.candidate, tested, ["test/native_help_localization_test.dart"])
        with self.assertRaisesRegex(ValueError, "wrong runtime source"):
            read_candidate(self.candidate, {**tested, "build_source": "c"*40})
        with self.assertRaisesRegex(ValueError, "non-test drift"):
            read_candidate(self.candidate, tested, ["lib/main.dart"])

    def test_reject_private_number_abi_and_matching_version_wrong_payload(self):
        for change in (
            {"version": "0.1.0-alpha.239", "native_code": 2239},
            {"architecture": "x86_64"},
            {"artifact_sha": "e" * 64, "locale_channel": "provisional-preview"},
            {"locale_channel": "provisional-preview"},
            {"identity": "org.ocfproject.ocf"},
        ):
            with self.subTest(change=change), self.assertRaises(ValueError):
                read_candidate(self.candidate, {**self.candidate, **change})

    def test_baseline_applies_to_exact_canonical_iphoneos_only(self):
        helper = existing.ReleaseTrainTest()
        row = helper.release(122)
        row["assets"][1]["name"] = "SHA256SUMS-ios.txt"
        row["assets"][0]["name"] = "ocf-preview_0.1.0-alpha.122_iphoneos_arm64_personal-signing.ipa"
        with helper.fake_git({f"{MOD.TAG}122": existing.OLDER}):
            previous = MOD.published_baseline(existing.NEWER, [helper.release(121), row])
            self.assertEqual(previous, existing.OLDER)
            asset = row["assets"][0]
            for invalid in ("iphonesimulator_arm64_personal-signing", "ios_arm64_requires-signing",
                            "iphoneos_x64_personal-signing"):
                asset["name"] = f"ocf-preview_0.1.0-alpha.122_{invalid}.ipa"
                self.assertEqual(MOD.published_baseline(existing.NEWER, [helper.release(121), row]), MOD.ANCHOR)
            asset["name"] = "ocf-preview_0.1.0-alpha.122_iphoneos_arm64_personal-signing.ipa"
            asset["digest"] = None
            self.assertEqual(MOD.published_baseline(existing.NEWER, [helper.release(121), row]), MOD.ANCHOR)
            asset["digest"] = "sha256:" + "d" * 64
            row["assets"].append(dict(asset))
            self.assertEqual(MOD.published_baseline(existing.NEWER, [helper.release(121), row]), MOD.ANCHOR)


if __name__ == "__main__":
    unittest.main()
