# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "packaging/apple/apple-sources-proof/inspect-macos-keychain-context.py"
spec = importlib.util.spec_from_file_location("keychain_context", HELPER)
context = importlib.util.module_from_spec(spec)
spec.loader.exec_module(context)


class AppleSourcesKeychainContext(unittest.TestCase):
    def test_only_entitlement_presence_and_no_identifier(self):
        raw = plistlib.dumps({"com.apple.application-identifier": "Synthetic.team.application",
                              "keychain-access-groups": ["Synthetic.private.group"],
                              "secret-example": "not-public"})
        facts = context.entitlement_facts(raw)
        self.assertEqual(facts, {"entitlements_readable": True,
                                 "has_application_identifier": True,
                                 "has_keychain_access_groups": True})
        self.assertNotIn("Synthetic", json.dumps(facts))
        self.assertNotIn("not-public", json.dumps(facts))

    def test_malformed_metadata_is_not_qualified(self):
        for raw in (b"", b"<plist><dict>", plistlib.dumps([])):
            with self.subTest(raw=raw):
                self.assertEqual(context.entitlement_facts(raw), {
                    "entitlements_readable": False, "has_application_identifier": False,
                    "has_keychain_access_groups": False})
        self.assertEqual(context.entitlement_facts(plistlib.dumps({
            "com.apple.application-identifier": "", "keychain-access-groups": [False, ""]})), {
                "entitlements_readable": True, "has_application_identifier": False,
                "has_keychain_access_groups": False})

    def test_failed_host_metadata_contains_no_raw_signature_or_session(self):
        with tempfile.TemporaryDirectory() as directory:
            app = Path(directory) / "fixture.app"
            (app / "Contents").mkdir(parents=True)
            (app / "Contents/Info.plist").write_bytes(plistlib.dumps({}))
            (app / "Contents/embedded.provisionprofile").write_text("synthetic-private-profile")
            def run(args, **kwargs):
                if args[0].endswith("codesign") and "-dv" in args:
                    return subprocess.CompletedProcess(args, 0, b"", b"Signature=adhoc\nIdentifier=PRIVATE")
                if args[0].endswith("codesign"):
                    return subprocess.CompletedProcess(args, 0, plistlib.dumps({
                        "com.apple.application-identifier": "PRIVATE"}), b"private diagnostics")
                self.assertEqual(kwargs["stdout"], subprocess.DEVNULL)
                self.assertEqual(kwargs["stderr"], subprocess.DEVNULL)
                return subprocess.CompletedProcess(args, 0)
            with patch.object(context.subprocess, "run", side_effect=run):
                facts = context.collect(app)
            self.assertTrue(facts["actual_app_present"])
            self.assertTrue(facts["ad_hoc_signature"])
            self.assertTrue(facts["has_application_identifier"])
            self.assertTrue(facts["has_embedded_profile"])
            self.assertTrue(all(type(value) is bool for key, value in facts.items() if key != "schema"))
            self.assertNotIn("PRIVATE", json.dumps(facts))
            self.assertNotIn("synthetic-private", json.dumps(facts))

    def test_secure_production_query_and_mandatory_host_pass_unchanged(self):
        storage = (ROOT / "native/audio_sources/apple/AppleSourceBookmarkStore.swift").read_text()
        channel = (ROOT / "native/audio_sources/apple/SourceChannels.swift").read_text()
        workflow = (ROOT / ".github/workflows/apple-sources-native-qualification.yml").read_text()
        fixture = (ROOT / "packaging/apple/apple-sources-host-proof.dart.template").read_text()
        self.assertIn("query[kSecUseDataProtectionKeychain as String]=true", storage)
        self.assertIn("kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly", storage)
        self.assertIn("bytes.count==32", storage)
        self.assertIn("guard status==errSecSuccess else { throw AppleSourceStorageError.keychain(stage:.add,status:status) }", storage)
        self.assertIn("case keychain(stage: AppleSourceSecurityStage, status: OSStatus)", storage)
        self.assertIn("guard result==errSecItemNotFound,create else", storage)
        self.assertIn("details:[\"stage\":stage.rawValue,\"status\":Int(status)]", channel)
        self.assertLess(channel.index("#if DEBUG"), channel.index('details:["stage":stage.rawValue'))
        self.assertLess(channel.index('details:["stage":stage.rawValue'), channel.index("#endif", channel.index("#if DEBUG")))
        self.assertIn('DispatchQueue.main.async{result(Self.failure("UNAVAILABLE"))}', channel)
        self.assertEqual(fixture.count("testWidgets("), 4)
        self.assertIn("actual host device-only encrypted bookmark store", fixture)
        self.assertIn("rethrow;", fixture)
        self.assertNotIn("skip:", fixture)
        self.assertIn("|| test_status=$?", workflow)
        self.assertIn('exit "$test_status"', workflow)
        self.assertLess(workflow.index('exit "$test_status"'), workflow.index("actual host SDK initialization, fixed invalid-link response"))
        self.assertIn("if: success()", workflow)
        self.assertNotIn("continue-on-error", workflow)
        self.assertNotIn("secrets.", workflow)


if __name__ == "__main__":
    unittest.main()
