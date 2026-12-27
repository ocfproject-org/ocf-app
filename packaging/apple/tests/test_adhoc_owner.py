"""Credential-free owner-private distribution fixtures; no actual device or signer."""
import copy
import datetime as dt
import importlib
import os
from pathlib import Path
import subprocess
import sys
import unittest

APPLE = Path(__file__).resolve().parents[1]
ROOT = APPLE.parents[1]
sys.path.insert(0, str(APPLE))
ad = importlib.import_module("adhoc-owner-admission")
rel = importlib.import_module("adhoc-owner-release")
try:
    transfer = importlib.import_module("adhoc-owner-transfer")
except ModuleNotFoundError as exc:
    if exc.name != "cryptography":
        raise
    transfer = None

BUNDLE = "org.ocfproject.ocf"
TEAM = "B4N594FPL6"
FIELDS = (BUNDLE, TEAM, "0.1.0", "340")
DEVICE = "ABCD0123-0123456789ABCDEF"
CERT = b"fixture certificate"
NOW = dt.datetime(2026, 12, 27)
ENT = {"application-identifier": TEAM + "." + BUNDLE,
       "com.apple.developer.team-identifier": TEAM, "get-task-allow": False}
PROFILE = {"UUID": "3e22e45b-2bcc-4ded-a764-570267274651",
           "ApplicationIdentifierPrefix": [TEAM], "TeamIdentifier": [TEAM],
           "Platform": ["iOS"], "ExpirationDate": dt.datetime(2027, 12, 27),
           "Entitlements": ENT, "DeveloperCertificates": [CERT], "ProvisionedDevices": [DEVICE]}
INFO = {"CFBundleIdentifier": BUNDLE, "CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "340",
        "CFBundleSupportedPlatforms": ["iPhoneOS"], "DTSDKName": "iphoneos26.5", "DTXcodeBuild": "17F42",
        "MinimumOSVersion": "15.0", "CFBundleDisplayName": "OCF", "CFBundleName": "OCF"}

class ProfileTests(unittest.TestCase):
    def validate(self, profile=PROFILE, device=rel.sha(DEVICE.lower().encode()), cert=rel.sha(CERT)):
        return rel.profile_for_legacy(profile, device, cert, BUNDLE, TEAM, NOW)
    def test_valid_exact_registered_device_profile_preserved(self):
        original = copy.deepcopy(PROFILE)
        uuid, scoped = self.validate()
        self.assertEqual(uuid, PROFILE["UUID"])
        self.assertNotIn("ProvisionedDevices", scoped)
        self.assertEqual(PROFILE, original)
        self.assertEqual(rel.export_options(BUNDLE, TEAM, uuid)["method"], "release-testing")
        self.assertEqual(rel.export_options(BUNDLE, TEAM, uuid)["destination"], "export")
    def test_wrong_device_profile_scope_or_certificate(self):
        for edits in ({"ProvisionedDevices": []}, {"ProvisionedDevices": [DEVICE, DEVICE]},
                      {"ProvisionedDevices": ["0" * 40]}, {"ProvisionsAllDevices": True},
                      {"Platform": ["tvOS"]}, {"TeamIdentifier": ["WRONGTEAM0"]},
                      {"ExpirationDate": NOW}, {"DeveloperCertificates": [b"wrong"]},
                      {"Entitlements": dict(ENT, **{"get-task-allow": True})},
                      {"Entitlements": dict(ENT, **{"beta-reports-active": True})},
                      {"ApplicationIdentifierPrefix": ["WRONGTEAM0"]}):
            with self.subTest(edits=edits), self.assertRaises(ValueError):
                self.validate(dict(PROFILE, **edits))
        self.assertRaises(ValueError, self.validate, PROFILE, "0" * 64)
        self.assertRaises(ValueError, self.validate, PROFILE, rel.sha(DEVICE.lower().encode()), "0" * 64)
        with self.assertRaises(ValueError):
            self.validate({k: v for k, v in PROFILE.items() if k != "ProvisionedDevices"})
    def test_signed_package_exact_identity_and_profile(self):
        def check(info=INFO, profile=PROFILE, ent=ENT, leaf=CERT):
            return rel.validate_signed(info, profile, PROFILE, ent, leaf, FIELDS, NOW,
                                       rel.sha(DEVICE.lower().encode()), rel.sha(CERT))
        check()
        for modifications in ({"CFBundleVersion": "339"}, {"TFInternalTestingOnly": True},
                             {"CFBundleIdentifier": BUNDLE + "Preview"}, {"CFBundleSupportedPlatforms": ["iPhoneSimulator"]},
                             {"DTXcodeBuild": "bad"}, {"CFBundleName": "Other"}):
            with self.subTest(modifications=modifications), self.assertRaises(ValueError):
                check(info=dict(INFO, **modifications))
        for ent in (dict(ENT, **{"beta-reports-active": True}),
                    dict(ENT, **{"get-task-allow": True}), dict(ENT, **{"keychain-access-groups": ["unrelated"]})):
            with self.assertRaises(ValueError):
                check(ent=ent)
        with self.assertRaises(ValueError):
            check(leaf=b"other")
        with self.assertRaises(ValueError):
            check(profile=dict(PROFILE, UUID="2e22e45b-2bcc-4ded-a764-570267274651"))

class AdmissionTests(unittest.TestCase):
    def test_exact_dispatch_and_negative_cases(self):
        env = {"GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": ad.REPO, "GITHUB_EVENT_NAME": "workflow_dispatch",
               "GITHUB_REF": "refs/heads/main", "GITHUB_REF_PROTECTED": "true", "GITHUB_RUN_ATTEMPT": "1",
               "GITHUB_RUN_ID": "12345", "OCF_ADHOC_ENABLED": "true", "OCF_ADHOC_SCOPE": "owner-registered-device",
               "OCF_REVIEWED_SHA": ad.SOURCE, "OCF_APPLE_BUILD_NUMBER": "340", "OCF_APPLE_VERSION": "0.1.0",
               "OCF_APPLE_BUNDLE_ID": BUNDLE, "OCF_APPLE_TEAM_ID": TEAM, "OCF_APPROVED_WORKFLOW_SHA": "a"*40,
               "GITHUB_SHA": "a"*40}
        self.assertEqual(ad.validate(env), "a"*40)
        for k in env:
            with self.subTest(k=k), self.assertRaises(ValueError):
                ad.validate(dict(env, **{k: "wrong"}))
    def test_all_actual_evidence_required(self):
        data = {"rules/branches/main": [{"type": "required_status_checks", "parameters": {"required_status_checks":
                 [{"context": name, "integration_id": 15368} for name in ad.CHECKS]}}],
                f"actions/runs/{ad.RUN}": {"id": ad.RUN, "path": ".github/workflows/app-release-candidates.yml",
                   "head_sha": ad.SOURCE, "head_branch": "main", "event": "push", "run_attempt": 1,
                   "status": "completed", "conclusion": "success"}}
        for name, cid in ad.CHECKS.items():
            data[f"check-runs/{cid}"] = {"id": cid, "name": name, "head_sha": ad.SOURCE,
                "status": "completed", "conclusion": "success", "app": {"id": 15368}}
        ad.verify_actual(data.__getitem__)
        for path in data:
            corrupt = copy.deepcopy(data)
            if path.startswith("rules"):
                corrupt[path] = []
            else:
                corrupt[path]["conclusion"] = "failure"
            with self.subTest(path=path), self.assertRaises(ValueError):
                ad.verify_actual(corrupt.__getitem__)

@unittest.skipIf(transfer is None, "cryptography only required by dedicated owner fixture workflow")
class TransferTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.key = transfer.rsa.generate_private_key(public_exponent=65537, key_size=3072)
        cls.other = transfer.rsa.generate_private_key(public_exponent=65537, key_size=3072)
        cls.fields = transfer.binding("c" * 40, "12345")
    def test_roundtrip_bound_to_exact_run_and_recipient(self):
        fixture = b"synthetic IPA includes private UDID-like data" * 100
        enc = transfer.encrypt(fixture, self.key.public_key(), self.fields)
        self.assertNotIn(fixture, enc)
        self.assertNotIn(b"private UDID-like data", enc)
        self.assertEqual(transfer.decrypt(enc, self.key, self.fields), fixture)
        self.assertNotEqual(transfer.encrypt(fixture, self.key.public_key(), self.fields), enc)
        for bad_key, bad_fields in [(self.other, self.fields),
                                    (self.key, transfer.binding("c"*40, "54321")),
                                    (self.key, transfer.binding("d"*40, "12345"))]:
            with self.assertRaises(Exception):
                transfer.decrypt(enc, bad_key, bad_fields)
        for bad in (enc[:-1], enc[:-1]+bytes([enc[-1]^1]), enc[:20], b"not the envelope"):
            with self.assertRaises(Exception):
                transfer.decrypt(bad, self.key, self.fields)
    def test_bad_key_and_empty_payload_rejected(self):
        small = transfer.rsa.generate_private_key(public_exponent=65537, key_size=2048)
        self.assertRaises(ValueError, transfer.encrypt, b"data", small.public_key(), self.fields)
        self.assertRaises(ValueError, transfer.encrypt, b"", self.key.public_key(), self.fields)

class WorkflowTests(unittest.TestCase):
    def test_only_dedicated_credentials_and_ciphertext_artifact(self):
        path = ROOT / ".github/workflows/apple-ios-adhoc-owner.yml"
        workflow = path.read_text()
        signer = (APPLE / "adhoc-owner-signing.sh").read_text()
        for marker in ("github.ref_protected", "github.run_attempt == '1'", "environment: apple-ios-adhoc-owner",
                       ad.SOURCE, "adhoc-owner-admission.py --actual", "apple-ios-production",
                       "owner-ipa.enc", "retention-days: 1", "if: always()"):
            self.assertIn(marker, workflow)
        for marker in ("apple-testflight", "APPLE_UPLOAD", "--upload-app", "id-token:", "contents: write",
                       "path: ${{ runner.temp }}/ocf-apple-adhoc-owner\n", "path: ${{ runner.temp }}/ocf-apple-adhoc-owner/verified.ipa"):
            self.assertNotIn(marker, workflow)
        self.assertIn("profile-pins", signer)
        self.assertIn("verify-runtime-native-exports.py", signer)
        self.assertIn("verify-native-localized-permissions.py", signer)
        self.assertIn("codesign --verify --deep --strict", signer)
        self.assertIn("adhoc-owner-transfer.py", signer)
        self.assertNotIn("altool", signer)
        self.assertNotIn("  upload)", signer)
        subprocess.run(["bash", "-n", str(APPLE/"adhoc-owner-signing.sh")], check=True)
