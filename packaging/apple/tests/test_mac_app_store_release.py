"""Credential-free native Mac App Store verification and workflow fixtures."""
import copy
import datetime as dt
import importlib.util
from pathlib import Path
import plistlib
import tempfile
import unittest
import sys
import subprocess
import os

APPLE = Path(__file__).resolve().parents[1]
REPO = APPLE.parents[1]
sys.path.insert(0, str(APPLE))
spec = importlib.util.spec_from_file_location("mac_store_release", APPLE / "mac-app-store-release.py")
mac = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mac)
TEAM = "ZZZZZZZZZZ"
BUNDLE = "org.ocfproject.ocf"
UID = "0e020fd9-390b-42a0-bdcb-3ae65fb78ef0"
NOW = dt.datetime(2030, 1, 1)
APP_SHA = "A" * 40
PKG_SHA = "B" * 40
APP_NAME = f"Apple Distribution: Synthetic ({TEAM})"
PKG_NAME = f"3rd Party Mac Developer Installer: Synthetic ({TEAM})"


def fixture():
    return {
        "UUID": UID, "Platform": ["OSX"], "ApplicationIdentifierPrefix": [TEAM],
        "TeamIdentifier": [TEAM], "CreationDate": NOW - dt.timedelta(days=1),
        "ExpirationDate": NOW + dt.timedelta(days=100),
        "Entitlements": {
            "com.apple.application-identifier": TEAM + "." + BUNDLE,
            "com.apple.developer.team-identifier": TEAM,
            "keychain-access-groups": [TEAM + ".*"],
            "beta-reports-active": True,
        },
        "DeveloperCertificates": [b"synthetic-test-certificate-not-valid-for-signing"],
    }


def signature(name=PKG_NAME, fingerprint="ab" * 32):
    return f"""Package "synthetic.pkg":
   Status: signed by a certificate trusted by macOS
   Certificate Chain:
    1. {name}
       SHA256 Fingerprint:
          {" ".join(fingerprint[i:i+2] for i in range(0,32,2))}
          {" ".join(fingerprint[i:i+2] for i in range(32,64,2))}
    2. Apple Worldwide Developer Relations Certification Authority
       SHA256 Fingerprint:
          {"CC " * 32}
"""


class MacStoreTests(unittest.TestCase):
    def test_profile_exact_and_wrong_delivery(self):
        self.assertEqual(mac.profile_uuid(fixture(), BUNDLE, TEAM, NOW), UID)
        for changes in ({"Platform": ["iOS"]}, {"TeamIdentifier": ["AAAAAAAAAA"]},
                        {"ApplicationIdentifierPrefix": ["AAAAAAAAAA"]},
                        {"ProvisionedDevices": []}, {"ProvisionsAllDevices": True},
                        {"ExpirationDate": NOW}, {"CreationDate": NOW + dt.timedelta(days=1)},
                        {"DeveloperCertificates": [b"1", b"2"]}):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                mac.profile_uuid({**fixture(), **changes}, BUNDLE, TEAM, NOW)
        for changes in ({"com.apple.application-identifier": TEAM + ".*"},
                        {"com.apple.application-identifier": TEAM + ".org.ocfproject.ocfPreview"},
                        {"com.apple.developer.team-identifier": "AAAAAAAAAA"},
                        {"application-identifier": TEAM + "." + BUNDLE},
                        {"get-task-allow": True}):
            p = fixture()
            p["Entitlements"].update(changes)
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                mac.profile_uuid(p, BUNDLE, TEAM, NOW)

    def test_identity_distinct_and_exact(self):
        text = f'  1) {APP_SHA} "{APP_NAME}"\n  2) {PKG_SHA} "{PKG_NAME}"\n     2 valid identities found\n'
        self.assertEqual(mac.identities(text, TEAM), (APP_SHA, PKG_NAME))
        for bad in (text.replace("3rd Party Mac Developer Installer:", "Developer ID Installer:"),
                    text.replace("Apple Distribution:", "Developer ID Application:"),
                    text.replace("2 valid", "1 valid"),
                    text.replace(PKG_SHA, APP_SHA),
                    text.replace(f"({TEAM})", "(AAAAAAAAAA)", 1)):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                mac.identities(bad, TEAM)

    def test_project_only_release_settings(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            p = root / "macos/Runner.xcodeproj/project.pbxproj"
            p.parent.mkdir(parents=True)
            original = (REPO / "macos/Runner.xcodeproj/project.pbxproj").read_text()
            p.write_text(original)
            mac.prepare_project(root, TEAM, APP_SHA, UID)
            patched = p.read_text()
            self.assertEqual(patched.count(f"CODE_SIGN_IDENTITY = {APP_SHA};"), 1)
            self.assertEqual(patched.count(f'PROVISIONING_PROFILE_SPECIFIER = "{UID}";'), 1)
            self.assertEqual(patched.count(f"DEVELOPMENT_TEAM = {TEAM};"), 1)
            self.assertNotIn("Developer ID", patched)
            with self.assertRaises(ValueError):
                mac.prepare_project(root, TEAM, APP_SHA, UID)

    def test_entitlements_narrow_exact_and_future_scoped_save(self):
        profile = fixture()
        expected = {"com.apple.security.app-sandbox": True, "com.apple.security.network.client": True,
                    "com.apple.security.device.audio-input": True,
                    "com.apple.security.files.user-selected.read-only": True}
        signed = {**expected, "com.apple.application-identifier": TEAM + "." + BUNDLE,
                  "com.apple.developer.team-identifier": TEAM,
                  "keychain-access-groups": [TEAM + "." + BUNDLE], "beta-reports-active": True}
        mac.validate_entitlements(signed, expected, profile, BUNDLE, TEAM)
        for changes in ({"com.apple.security.app-sandbox": False},
                        {"com.apple.security.files.downloads.read-write": True},
                        {"com.apple.security.get-task-allow": True},
                        {"keychain-access-groups": [TEAM + ".other"]},
                        {"com.apple.security.files.user-selected.read-write": True}):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                mac.validate_entitlements({**signed, **changes}, expected, profile, BUNDLE, TEAM)
        # The later selected SavePanel route is allowed only if source-reviewed.
        new_expected = {k:v for k,v in expected.items() if not k.endswith("read-only")}
        new_expected["com.apple.security.files.user-selected.read-write"] = True
        new_signed = {k:v for k,v in signed.items() if not k.endswith("read-only")}
        new_signed["com.apple.security.files.user-selected.read-write"] = True
        mac.validate_entitlements(new_signed, new_expected, profile, BUNDLE, TEAM)

    def test_inspect_exact_profile_leaf_signed_app(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            expected = fixture()
            for path in ("expected-profile.plist", "embedded-profile.plist"):
                (root / path).write_bytes(plistlib.dumps(expected))
            (root / "signing-leaf0").write_bytes(expected["DeveloperCertificates"][0])
            info = {"CFBundleIdentifier": BUNDLE, "CFBundlePackageType": "APPL",
                    "CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "12",
                    "CFBundleSupportedPlatforms": ["MacOSX"], "CFBundleExecutable": "OCF",
                    "LSMinimumSystemVersion": "12.0", "DTSDKName": "macosx26.5"}
            (root / "info.plist").write_bytes(plistlib.dumps(info))
            expected_ent = {"com.apple.security.app-sandbox": True}
            signed_ent = {**expected_ent, "com.apple.application-identifier": TEAM + "." + BUNDLE,
                          "com.apple.developer.team-identifier": TEAM}
            (root / "source.plist").write_bytes(plistlib.dumps(expected_ent))
            (root / "entitlements.plist").write_bytes(plistlib.dumps(signed_ent))
            (root / "signature.log").write_text(f"TeamIdentifier={TEAM}\nAuthority={APP_NAME}\n")
            fields = (BUNDLE, TEAM, "0.1.0", "12")
            mac.inspect(root, root / "source.plist", fields, NOW)
            info_path = root / "info.plist"
            original_info = plistlib.loads(info_path.read_bytes())
            public_info = dict(original_info, CFBundleShortVersionString="1.0", CFBundleVersion="362")
            info_path.write_bytes(plistlib.dumps(public_info))
            public_fields = (BUNDLE, TEAM, "1.0", "362")
            mac.inspect(root, root / "source.plist", public_fields, NOW)
            for bad_info in (dict(public_info, TFInternalTestingOnly=True),
                             dict(public_info, CFBundleShortVersionString="0.1.0"),
                             dict(public_info, CFBundleVersion="361")):
                info_path.write_bytes(plistlib.dumps(bad_info))
                with self.assertRaises(ValueError):
                    mac.inspect(root, root / "source.plist", public_fields, NOW)
            info_path.write_bytes(plistlib.dumps(original_info))
            bad = copy.deepcopy(expected)
            bad["UUID"] = "2e020fd9-390b-42a0-bdcb-3ae65fb78ef0"
            (root / "embedded-profile.plist").write_bytes(plistlib.dumps(bad))
            with self.assertRaises(ValueError):
                mac.inspect(root, root / "source.plist", fields, NOW)
            (root / "embedded-profile.plist").write_bytes(plistlib.dumps(expected))
            (root / "signing-leaf0").write_bytes(b"wrong")
            with self.assertRaises(ValueError):
                mac.inspect(root, root / "source.plist", fields, NOW)

    def test_signature_fingerprint_and_wrong_installer(self):
        mac.package_signature(signature(), PKG_NAME, "ab" * 32)
        for bad in (signature().replace("signed by a certificate trusted by macOS", "no signature"),
                    signature(name=PKG_NAME.replace("3rd Party Mac Developer Installer:", "Developer ID Installer:")),
                    signature(fingerprint="cd" * 32)):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                mac.package_signature(bad, PKG_NAME, "ab" * 32)

    def test_pkg_tree_exact_and_tamper(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            app = root / "OCF.app"
            payload = root / "expanded/sub.pkg/Payload/OCF.app"
            for path in (app, payload):
                path.mkdir(parents=True)
                (path / "file").write_bytes(b"exact")
                (path / "link").symlink_to("file")
            (payload.parent.parent / "PackageInfo").write_text('<pkg-info install-location="/Applications"/>')
            self.assertEqual(mac.check_package_tree(app, root / "expanded"), payload)
            (payload.parent / "extra").write_text("unexpected")
            with self.assertRaises(ValueError):
                mac.check_package_tree(app, root / "expanded")
            (payload.parent / "extra").unlink()
            (payload.parent.parent / "Scripts").mkdir()
            with self.assertRaises(ValueError):
                mac.check_package_tree(app, root / "expanded")
            (payload.parent.parent / "Scripts").rmdir()
            (payload / "file").write_bytes(b"altered")
            with self.assertRaises(ValueError):
                mac.check_package_tree(app, root / "expanded")
            (payload / "file").write_bytes(b"exact")
            (payload / "link").unlink()
            (payload / "link").symlink_to("/unexpected")
            with self.assertRaises(ValueError):
                mac.check_package_tree(app, root / "expanded")

    def test_store_specific_hold_cannot_be_lifted_by_flags(self):
        result = subprocess.run([sys.executable, str(APPLE / "mac-app-store-readiness.py")],
                                capture_output=True, check=False,
                                env={**os.environ, "APPLE_MAC_APP_STORE_SIGNING_ENABLED":"true",
                                     "APPLE_MAC_APP_STORE_UPLOAD_ENABLED":"true"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"held", result.stderr)

    def test_runtime_guard_and_native_rehearsal_are_credential_free_and_strict(self):
        project = (REPO / "macos/Runner.xcodeproj/project.pbxproj").read_text()
        self.assertEqual(project.count('STRIP_STYLE = "non-global";'), 1)
        signing = (APPLE / "mac-app-store-signing.sh").read_text()
        core = (APPLE / "mac-app-store-signing-core.sh").read_text()
        self.assertIn('mac-app-store-runtime-check.sh "$work" "$app"', core)
        self.assertNotIn("labs_visual_enable labs_visual_read", core)
        self.assertIn("mac_store_build", signing)
        self.assertIn("source packaging/apple/mac-app-store-signing-core-v2.sh", signing)
        guard = (APPLE / "mac-app-store-runtime-check.sh").read_text()
        for field in ("for arch in arm64 x86_64", "lipo", "dyld_info -exports",
                      "verify-runtime-native-exports.py", "verify-native-localized-permissions.py",
                      "PrivacyInfo.xcprivacy", "platform MACOS"):
            self.assertIn(field, guard)
        startup = (APPLE / "mac-app-store-native-rehearsal.sh").read_text()
        for field in ("CODE_SIGNING_ALLOWED=NO", "CODE_SIGNING_REQUIRED=NO",
                      "mac-app-store-runtime-check.sh", "package-tree",
                      "MAC_STORE_NATIVE_UNSIGNED_PACKAGE_PASS"):
            self.assertIn(field, startup)
        workflow = (REPO / ".github/workflows/apple-mac-app-store-native-rehearsal.yml").read_text()
        for field in ("workflow_dispatch:", "github.ref_protected", "inputs.source == github.sha",
                      "github.run_attempt == 1", "mac-app-store-native-rehearsal.sh"):
            self.assertIn(field, workflow)
        for forbidden in ("secrets.", "environment:", "APPLE_MAC_APP_STORE_SIGNING_ENABLED", "pull_request:"):
            self.assertNotIn(forbidden, workflow)
        for forbidden in ("altool", "notarytool", "security import", "codesign --sign"):
            self.assertNotIn(forbidden, startup)

    def test_workflow_hard_gate_separate_from_existing_channels(self):
        workflow = (REPO / ".github/workflows/apple-mac-app-store.yml").read_text()
        self.assertIn("environment: apple-testflight", workflow)
        self.assertIn("vars.APPLE_MAC_APP_STORE_SIGNING_ENABLED == 'true'", workflow)
        self.assertIn("vars.APPLE_MAC_APP_STORE_UPLOAD_ENABLED == 'true'", workflow)
        self.assertIn("github.ref_protected", workflow)
        self.assertIn("needs: production-payload", workflow)
        hold = workflow.index("public-store-delivery-admission.py macos")
        self.assertLess(hold, workflow.index("candidate:"))
        self.assertLess(workflow.index("public-store-upload-reservation.py reserve MAC_OS"), workflow.index("candidate:"))
        signing = (APPLE / "mac-app-store-signing.sh").read_text()
        self.assertIn("python3 packaging/apple/public-store-upload-reservation.py verify MAC_OS", signing)
        self.assertLess(hold, workflow.index("secrets."))
        for secret in ("APPLE_DISTRIBUTION_P12_BASE64", "APPLE_DISTRIBUTION_P12_PASSWORD",
                       "APPLE_MAC_APP_STORE_PROVISIONING_PROFILE_BASE64",
                       "APPLE_MAC_INSTALLER_DISTRIBUTION_P12_BASE64", "APPLE_MAC_INSTALLER_DISTRIBUTION_P12_PASSWORD",
                       "APPLE_UPLOAD_KEY_ID", "APPLE_UPLOAD_ISSUER_ID", "APPLE_UPLOAD_P8"):
            self.assertIn("secrets." + secret, workflow)
        for forbidden in ("secrets.APPLE_PROVISIONING_PROFILE_BASE64",
                          "secrets.APPLE_APP_SPECIFIC_PASSWORD", "secrets.APPLE_DEVELOPER_ID"):
            self.assertNotIn(forbidden, workflow)
        rehearsal = (REPO / ".github/workflows/apple-mac-app-store-rehearsal.yml").read_text()
        self.assertNotIn("secrets.", rehearsal)
        self.assertIn("UNSIGNED_SYNTHETIC_MAC_PACKAGE_PASS", rehearsal)


if __name__ == "__main__":
    unittest.main()
