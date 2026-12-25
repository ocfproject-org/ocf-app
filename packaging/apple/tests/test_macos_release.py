"""Credential-free tests only: no Apple identity or actual signer is invoked."""
import importlib.util
from pathlib import Path
import plistlib
import tempfile
import unittest

APPLE = Path(__file__).resolve().parents[1]
REPO = APPLE.parents[1]
import sys
sys.path.insert(0, str(APPLE))
spec = importlib.util.spec_from_file_location("macos_release", APPLE / "macos-release.py")
mac = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mac)
TEAM = "OCFTEAM001"
CERT = "A" * 40
VALID = f'  1) {CERT} "Developer ID Application: Synthetic Fixture ({TEAM})"\n     1 valid identities found\n'

class MacReleaseTest(unittest.TestCase):
    def test_identity(self):
        self.assertEqual(mac.identity(VALID, TEAM), CERT)
        for value in (VALID.replace("Developer ID Application", "Developer ID Installer"),
                      VALID.replace("Developer ID Application", "Apple Distribution"),
                      VALID.replace(TEAM, "OTHERTEAM0"),
                      VALID.replace("1 valid", "2 valid"),
                      VALID + VALID,
                      ""):
            with self.assertRaises(ValueError):
                mac.identity(value, TEAM)

    def test_projects_only_runner_release(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            dest = root / "macos/Runner.xcodeproj/project.pbxproj"
            dest.parent.mkdir(parents=True)
            before = (REPO / "macos/Runner.xcodeproj/project.pbxproj").read_text()
            dest.write_text(before)
            mac.project(root, TEAM, CERT)
            after = dest.read_text()
            self.assertEqual(after.count("ENABLE_HARDENED_RUNTIME = YES;"), 1)
            self.assertEqual(after.count("DEVELOPMENT_TEAM = " + TEAM), 1)
            self.assertEqual(after.count("PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocfPreview.RunnerTests;"), 3)
            self.assertEqual(after.count("CODE_SIGN_ENTITLEMENTS"), before.count("CODE_SIGN_ENTITLEMENTS"))
            self.assertEqual(plistlib.loads((root / "DeveloperIDExport.plist").read_bytes())["method"], "developer-id")
            with self.assertRaises(ValueError):
                mac.project(root, TEAM, CERT)

    def test_exact_signed_product_identity_and_entitlements(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            info_path = root / "export/OCF.app/Contents/Info.plist"
            info_path.parent.mkdir(parents=True)
            info = {
                "CFBundleIdentifier": "org.ocfproject.ocf", "CFBundlePackageType": "APPL",
                "CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "9007",
                "CFBundleSupportedPlatforms": ["MacOSX"], "LSMinimumSystemVersion": "12.0",
            }
            ent = {"com.apple.security.app-sandbox": True, "com.apple.security.network.client": True}
            expected = root / "expected.plist"
            expected.write_bytes(plistlib.dumps(ent))
            (root / "entitlements.plist").write_bytes(plistlib.dumps(ent))
            signature = (f"TeamIdentifier={TEAM}\nAuthority=Developer ID Application: Synthetic Fixture ({TEAM})\n"
                         "CodeDirectory v=20500 size=123 flags=0x10000(runtime) hashes=2\nTimestamp=synthetic\n")
            log = root / "signature.log"
            log.write_text(signature)
            info_path.write_bytes(plistlib.dumps(info))
            mac.inspect(root, TEAM, "9007", expected)
            for key, value in (("CFBundleIdentifier","org.ocfproject.ocfPreview"),
                               ("CFBundleVersion","9008"),("CFBundleSupportedPlatforms",["iPhoneOS"])):
                info_path.write_bytes(plistlib.dumps(dict(info, **{key:value})))
                with self.assertRaises(ValueError):
                    mac.inspect(root, TEAM, "9007", expected)
            info_path.write_bytes(plistlib.dumps(info))
            for text in (signature.replace("runtime", "none"), signature.replace("Timestamp=", "Date="),
                         signature.replace("Developer ID Application","Apple Distribution")):
                log.write_text(text)
                with self.assertRaises(ValueError):
                    mac.inspect(root, TEAM, "9007", expected)
            log.write_text(signature)
            (root / "entitlements.plist").write_bytes(plistlib.dumps(dict(ent, **{"com.apple.security.get-task-allow":True})))
            with self.assertRaises(ValueError):
                mac.inspect(root, TEAM, "9007", expected)

    def test_notary_response(self):
        mac.accepted('{"status":"Accepted","id":"12345678-abcd-1234-abcd-123456789abc"}')
        for bad in ('{}','{"status":"Accepted","id":"bad"}',
                    '{"status":"Invalid","id":"12345678-abcd-1234-abcd-123456789abc"}'):
            with self.assertRaises(ValueError):
                mac.accepted(bad)

if __name__ == "__main__":
    unittest.main()
