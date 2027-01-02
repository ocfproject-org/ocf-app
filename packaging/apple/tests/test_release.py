"""No Apple account, real certificate, device, or Xcode needed for these fixtures."""
import copy
import datetime as dt
import os
import plistlib
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

APPLE = Path(__file__).resolve().parents[1]
REPO = APPLE.parents[1]
sys.path.insert(0, str(APPLE))
from release import config, export_options, prepare_project, profile_uuid, validate_signed  # noqa: E402

BUNDLE = "org.ocfproject.ocf"
TEAM = "OCFTEAM001"
LEGACY_PREFIX = "LEGACY0001"
GOOD_INFO = {
    "CFBundleIdentifier": BUNDLE,
    "CFBundleShortVersionString": "0.1.0",
    "CFBundleVersion": "86",
    "CFBundleSupportedPlatforms": ["iPhoneOS"],
    "DTSDKName": "iphoneos26.5",
    "DTXcodeBuild": "17F42",
    "MinimumOSVersion": "15.0",
}
GOOD_ENTITLEMENTS = {
    "application-identifier": f"{LEGACY_PREFIX}.{BUNDLE}",
    "com.apple.developer.team-identifier": TEAM,
    "get-task-allow": False,
    "beta-reports-active": True,
}
GOOD_PROFILE = {
    "UUID": "3e22e45b-2bcc-4ded-a764-570267274651",
    "ApplicationIdentifierPrefix": [LEGACY_PREFIX],
    "ExpirationDate": dt.datetime(2027, 12, 6),
    "Platform": ["iOS"],
    "TeamIdentifier": [TEAM],
    "Entitlements": GOOD_ENTITLEMENTS,
    "DeveloperCertificates": [b"fake test certificate"],
}
NOW = dt.datetime(2026, 12, 6)
ENV = {
    "OCF_APPLE_BUNDLE_ID": BUNDLE,
    "OCF_APPLE_TEAM_ID": TEAM,
    "OCF_APPLE_VERSION": "0.1.0",
    "OCF_APPLE_BUILD_NUMBER": "86",
    "OCF_REVIEWED_SHA": "a" * 40,
}


class ReleaseTest(unittest.TestCase):
    def test_standard_macos_release_sandbox_has_only_outbound_selected_read_write_and_microphone(self):
        runner = REPO / "macos/Runner"
        self.assertEqual(plistlib.loads((runner / "Release.entitlements").read_bytes()), {
            "com.apple.security.app-sandbox": True,
            "com.apple.security.network.client": True,
            "com.apple.security.files.user-selected.read-write": True,
            "com.apple.security.device.microphone": True,
            "com.apple.security.device.audio-input": True,
        })
        self.assertEqual(plistlib.loads((runner / "DebugProfile.entitlements").read_bytes()), {
            "com.apple.security.app-sandbox": True,
            "com.apple.security.cs.allow-jit": True,
            "com.apple.security.network.server": True,
            "com.apple.security.network.client": True,
            "com.apple.security.files.user-selected.read-write": True,
            "com.apple.security.device.microphone": True,
            "com.apple.security.device.audio-input": True,
        })

    def test_valid_config(self):
        self.assertEqual(config(ENV), (BUNDLE, TEAM, "0.1.0", "86"))

    def test_public_store_version_is_explicitly_separate_from_legacy_alpha(self):
        public = dict(ENV, OCF_APPLE_VERSION="1.0", OCF_APPLE_PUBLIC_STORE_VERSION="1.0",
                      OCF_APPLE_BUILD_NUMBER="362")
        fields = config(public)
        self.assertEqual(fields, (BUNDLE, TEAM, "1.0", "362"))
        self.assertIs(export_options(fields, GOOD_PROFILE["UUID"])["testFlightInternalTestingOnly"], False)
        self.assertNotIn("testFlightInternalTestingOnly", export_options(config(ENV), GOOD_PROFILE["UUID"]))
        for version, marker in (("1.0", ""), ("0.1.0", "1.0"), ("1.0.0", "1.0"), ("1.0", "1.0.0")):
            with self.subTest(version=version, marker=marker), self.assertRaises(ValueError):
                config(dict(public, OCF_APPLE_VERSION=version, OCF_APPLE_PUBLIC_STORE_VERSION=marker))
        info = dict(GOOD_INFO, CFBundleShortVersionString="1.0", CFBundleVersion="362")
        validate_signed(info, GOOD_PROFILE, GOOD_PROFILE, GOOD_ENTITLEMENTS,
                        GOOD_PROFILE["DeveloperCertificates"][0], fields, NOW)
        for bad in (dict(info, TFInternalTestingOnly=True), dict(info, CFBundleShortVersionString="0.1.0"),
                    dict(info, CFBundleVersion="361")):
            with self.assertRaises(ValueError):
                validate_signed(bad, GOOD_PROFILE, GOOD_PROFILE, GOOD_ENTITLEMENTS,
                                GOOD_PROFILE["DeveloperCertificates"][0], fields, NOW)
        for script in ("signing.sh", "mac-app-store-signing-core.sh"):
            body = (APPLE / script).read_text()
            self.assertIn('--dart-define="OCF_APP_VERSION=0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER"', body)
            self.assertIn('--build-name "$OCF_APPLE_VERSION"', body)

    def test_standard_ios_signer_reuses_current_native_and_frozen_content_checks(self):
        workflow = (REPO / '.github/workflows/apple-testflight.yml').read_text()
        signer = (APPLE / 'signing.sh').read_text()
        self.assertIn('stage-localized-release-notes.py', workflow)
        self.assertIn('OCF_LOCALE_PYTHON',workflow)
        for pinned in ('PyYAML==6.0.3','jsonschema==4.26.0'):
            self.assertIn(pinned,workflow)
            self.assertLess(workflow.index(pinned),workflow.index('public-store-stage.sh'))
        self.assertLess(workflow.index('stage-localized-release-notes.py'), workflow.index('secrets.APPLE_DISTRIBUTION'))
        self.assertIn('verify-runtime-native-exports.py', signer)
        self.assertIn('xcrun dyld_info -exports', signer)
        self.assertNotIn('labs_visual_enable labs_visual_read', signer)
        self.assertIn('verify-native-localized-permissions.py', signer)
        self.assertIn('Packaged privacy manifest differs', signer)
        self.assertIn('release-notes-$locale.json', signer)

    def test_default_or_unsafe_config_is_rejected(self):
        self.assertRaises(ValueError, config, {})
        for name, value in (
                ("BUNDLE_ID", "org.evil.example"),
                ("BUNDLE_ID", "org.ocfproject.ocfPreview"),
                ("BUNDLE_ID", "org.ocfproject.other"),
                ("VERSION", "0.1.1"),
                ("BUILD_NUMBER", "10000"),
                ("BUNDLE_ID", "org.ocfproject.bad\nline"),
                ("TEAM_ID", "OCF"),
                ("VERSION", "0.1.0-alpha.85"),
                ("VERSION", "0.1"),
                ("BUILD_NUMBER", "0"),
                ("BUILD_NUMBER", "0001"),
                ("BUILD_NUMBER", "`x`"),
                ("REVIEWED_SHA", "a" * 7)):
            with self.subTest(name=name, value=value):
                key = name if name == "REVIEWED_SHA" else "APPLE_" + name
                self.assertRaises(ValueError, config, dict(ENV, **{"OCF_" + key: value}))

    def test_targeted_project_change_preserves_debug_tests_and_profile(self):
        original = (REPO / "ios/Runner.xcodeproj/project.pbxproj").read_text()
        new = prepare_project(original, BUNDLE, TEAM, GOOD_PROFILE["UUID"])
        self.assertEqual(new.count("PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocf;"), 1)
        for field in ("CODE_SIGN_STYLE = Manual;", "DEVELOPMENT_TEAM = " + TEAM + ";",
                      "PROVISIONING_PROFILE_SPECIFIER = "):
            self.assertIn(field, new)
        self.assertEqual(new.count("org.ocfproject.ocfPreview.RunnerTests;"), 3)
        # Actual Xcode device archive strip-all removes native Dart FFI
        # exports. Preserve the reviewed external-symbol stripping setting
        # through ephemeral production project signing preparation.
        self.assertEqual(original.count('STRIP_STYLE = "non-global";'), 1)
        for marker in ("$(OCF_APPLE_AUDIO_LDFLAGS)", "Build OCF native audio", "ENABLE_DEBUG_DYLIB = NO;",
                       'STRIP_STYLE = "non-global";'):
            self.assertGreater(original.count(marker), 0)
            self.assertEqual(new.count(marker), original.count(marker))
        self.assertRaises(ValueError, prepare_project, new, BUNDLE, TEAM, GOOD_PROFILE["UUID"])
        self.assertRaises(ValueError, prepare_project,
                          original.replace("INFOPLIST_FILE = Runner/Info.plist;", "INFOPLIST_FILE = Other;"),
                          BUNDLE, TEAM, GOOD_PROFILE["UUID"])

    def test_store_profile_accepts_known_apple_visionos_aliases_only_alongside_ios(self):
        for platforms in (["iOS"], ["iOS", "xrOS"], ["iOS", "visionOS"],
                          ["iOS", "xrOS", "visionOS"], ["visionOS", "iOS", "xrOS"]):
            with self.subTest(platforms=platforms):
                profile = dict(GOOD_PROFILE, Platform=platforms)
                self.assertEqual(profile_uuid(profile, BUNDLE, TEAM, NOW), profile["UUID"])
                validate_signed(GOOD_INFO, profile, profile, GOOD_ENTITLEMENTS,
                                profile["DeveloperCertificates"][0], config(ENV), NOW)

    def test_store_profile_rejects_wrong_platform_device_team_certificate_or_expiry(self):
        self.assertEqual(profile_uuid(GOOD_PROFILE, BUNDLE, TEAM, NOW), GOOD_PROFILE["UUID"])
        for updates in (
                {"TeamIdentifier": ["BADTEAM001"]},
                {"ProvisionedDevices": ["not-a-real-device"]},
                {"ProvisionsAllDevices": True},
                {"Platform": ["macOS"]},
                {"Platform": ["iOS", "macOS"]},
                {"Platform": ["iOS", "tvOS"]},
                {"Platform": ["iOS", "watchOS"]},
                {"Platform": ["iOS", "futureOS"]},
                {"Platform": ["xrOS", "visionOS"]},
                {"Platform": ["iOS", "iOS"]},
                {"Platform": ["iOS", "xrOS", "xrOS"]},
                {"Platform": ["iOS", {}]},
                {"Platform": "iOS"},
                {"Platform": []},
                {"Platform": None},
                {"ExpirationDate": NOW},
                {"DeveloperCertificates": []},
                {"Entitlements": dict(GOOD_ENTITLEMENTS, **{"get-task-allow": True})},
                {"Entitlements": dict(GOOD_ENTITLEMENTS, **{"application-identifier": "LEGACY0001.*"})}):
            with self.subTest(updates=updates):
                self.assertRaises(ValueError, profile_uuid, dict(GOOD_PROFILE, **updates), BUNDLE, TEAM, NOW)

    def validate(self, *, info=GOOD_INFO, signed=GOOD_ENTITLEMENTS, profile=GOOD_PROFILE, leaf=None):
        validate_signed(info, profile, GOOD_PROFILE, signed,
                        GOOD_PROFILE["DeveloperCertificates"][0] if leaf is None else leaf,
                        config(ENV), NOW)

    def test_ipa_identity_and_entitlements(self):
        self.validate()
        for edits in (
                {"CFBundleIdentifier": "org.ocfproject.preview"},
                {"CFBundleShortVersionString": "0.1.1"},
                {"CFBundleVersion": "87"},
                {"DTSDKName": "iphoneos25.0"},
                {"DTSDKName": "iphonesimulator26.5"},
                {"MinimumOSVersion": "12.0"},
                {"CFBundleSupportedPlatforms": ["iPhoneSimulator"]}):
            with self.subTest(edits=edits):
                with self.assertRaises(ValueError):
                    self.validate(info=dict(GOOD_INFO, **edits))
        for edits in (
                {"get-task-allow": True},
                {"beta-reports-active": "true"},
                {"keychain-access-groups": ["group.other.app"]},
                {"com.apple.developer.healthkit": True},
                {"com.apple.developer.team-identifier": "BADTEAM001"}):
            with self.subTest(edits=edits):
                with self.assertRaises(ValueError):
                    self.validate(signed=dict(GOOD_ENTITLEMENTS, **edits))
        other = copy.deepcopy(GOOD_PROFILE)
        other["DeveloperCertificates"] = [b"not reviewed"]
        with self.assertRaises(ValueError):
            self.validate(profile=other)
        with self.assertRaises(ValueError):
            self.validate(leaf=b"not reviewed")

    def test_release_helper_refuses_non_host_and_upload_without_both_flags(self):
        proc = subprocess.run(["bash", str(APPLE / "signing.sh"), "upload"],
                              env={"PATH": os.environ["PATH"]}, capture_output=True, text=True)
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("canonical hosted repository", proc.stderr)
        with tempfile.TemporaryDirectory() as temp:
            env = {
                **ENV, "PATH": os.environ["PATH"], "HOME": temp, "RUNNER_TEMP": temp,
                "GITHUB_ACTIONS": "true", "RUNNER_OS": "macOS",
                "GITHUB_REPOSITORY": "ocfproject-org/ocf-app", "GITHUB_REF": "refs/heads/main",
                "GITHUB_REF_PROTECTED": "true",
            }
            for request, enabled in (("false", "true"), ("true", "false")):
                with self.subTest(request=request, enabled=enabled):
                    proc = subprocess.run(["bash", str(APPLE / "signing.sh"), "upload"],
                                          env={**env, "OCF_APPLE_UPLOAD_REQUESTED": request,
                                               "OCF_APPLE_UPLOAD_ENABLED": enabled},
                                          capture_output=True, text=True)
                    self.assertNotEqual(proc.returncode, 0)
                    self.assertIn("both upload gates", proc.stderr)

    def test_upload_rejects_replaced_ipa_before_looking_at_upload_credentials(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "ocf-apple-testflight"
            root.mkdir()
            (root / "verified-sha256").write_text("0" * 64)
            (root / "verified.ipa").write_bytes(b"replaced")
            env = {
                **ENV, "PATH": os.environ["PATH"], "HOME": temp, "RUNNER_TEMP": temp,
                "GITHUB_ACTIONS": "true", "RUNNER_OS": "macOS",
                "GITHUB_REPOSITORY": "ocfproject-org/ocf-app", "GITHUB_REF": "refs/heads/main",
                "GITHUB_REF_PROTECTED": "true", "OCF_APPLE_UPLOAD_REQUESTED": "true",
                "OCF_APPLE_UPLOAD_ENABLED": "true",
                "OCF_REVIEWED_SHA": subprocess.check_output(
                    ["git", "rev-parse", "HEAD"], cwd=REPO, text=True).strip(),
            }
            proc = subprocess.run(["bash", str(APPLE / "signing.sh"), "upload"],
                                  cwd=REPO, env=env, capture_output=True, text=True)
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn("IPA changed after verification", proc.stderr)


if __name__ == "__main__":
    unittest.main()
