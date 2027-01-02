# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
import plistlib
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
VERIFIER = ROOT / "packaging/apple/verify-guided-macos-host-entitlements.py"
spec = importlib.util.spec_from_file_location("macos_host_entitlements", VERIFIER)
MODULE = importlib.util.module_from_spec(spec)
spec.loader.exec_module(MODULE)


class GuidedMacHostEntitlementsTest(unittest.TestCase):
    def test_debug_profile_matches_release_plus_driver(self):
        runner = ROOT / "macos/Runner"
        release = plistlib.loads((runner / "Release.entitlements").read_bytes())
        debug = plistlib.loads((runner / "DebugProfile.entitlements").read_bytes())
        self.assertEqual(set(debug) - set(release), {
            "com.apple.security.cs.allow-jit", "com.apple.security.network.server",
        })
        self.assertTrue(all(debug[key] is value for key, value in release.items()))
        self.assertEqual(debug, MODULE.EXPECTED)
        self.assertTrue(MODULE.valid_entitlements(plistlib.dumps(debug)))
        self.assertTrue(MODULE.valid_entitlements(plistlib.dumps(dict(
            debug, **{MODULE.OPTIONAL_DEBUG: True}))))

    def test_missing_false_extra_malformed_entitlements_fail_closed(self):
        expected = MODULE.EXPECTED
        for key in expected:
            missing = {name: value for name, value in expected.items() if name != key}
            for actual in (missing, dict(expected, **{key: False}),
                           dict(expected, **{key: 1})):
                with self.subTest(actual=actual):
                    self.assertFalse(MODULE.valid_entitlements(plistlib.dumps(actual)))
        for key in ("com.apple.security.temporary-exception.mach-lookup.global-name",
                    "com.apple.security.files.downloads.read-write",
                    "com.apple.application-identifier",
                    "keychain-access-groups"):
            self.assertFalse(MODULE.valid_entitlements(plistlib.dumps(
                dict(expected, **{key: ["synthetic-should-not-be-disclosed"]}))))
        self.assertFalse(MODULE.valid_entitlements(plistlib.dumps(
            dict(expected, **{MODULE.OPTIONAL_DEBUG: False}))))
        for invalid in (b"", b"not a plist", b"<plist><dict>", plistlib.dumps([])):
            self.assertFalse(MODULE.valid_entitlements(invalid))

    def test_cli_rejects_without_printing_raw_entitlement_values(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "actual.plist"
            path.write_bytes(plistlib.dumps(dict(MODULE.EXPECTED,
                **{"com.apple.application-identifier": "private-synthetic-identity"})))
            result = subprocess.run([sys.executable, str(VERIFIER), str(path)],
                                    capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(result.stdout, "")
            self.assertEqual(result.stderr.strip(),
                             "GUIDED_MACOS_HOST_ENTITLEMENTS_INVALID")
            self.assertNotIn("private-synthetic-identity", result.stderr)
            path.write_bytes(plistlib.dumps(MODULE.EXPECTED))
            result = subprocess.run([sys.executable, str(VERIFIER), str(path)],
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0)
            self.assertEqual(result.stdout.strip(), "GUIDED_MACOS_HOST_ENTITLEMENTS_PASS")

    def test_actual_macos_signature_checked_before_driver_natively(self):
        script = (ROOT / "packaging/apple/apple-guided-native-host-proof.sh").read_text()
        native = script.split('phase_command build flutter build macos', 1)[1]
        ordered = ('codesign --verify --deep --strict "$app"',
                   "grep -Fx 'Signature=adhoc'",
                   'codesign -d --entitlements :- "$app"',
                   'verify-guided-macos-host-entitlements.py',
                   'driver_checkpoint start',
                   'flutter drive --debug --no-pub -d macos')
        positions = [native.index(marker) for marker in ordered]
        self.assertEqual(positions, sorted(positions))
        self.assertNotIn('|| true', native[:positions[4]])

    def test_offline_scene_network_and_file_policies_stay_fail_closed(self):
        host = (ROOT / "native/apple/GuidedVisualHost.swift").read_text()
        rules = re.search(r'let encoded = #"(.+)"#', host)
        self.assertIsNotNone(rules)
        self.assertEqual(json.loads(rules[1]), [
            {"trigger": {"url-filter": "^" + scheme + ":"}, "action": {"type": "block"}}
            for scheme in ("http", "https", "ftp", "file", "ws", "wss")
        ])
        self.assertIn("default-src 'none'", host)
        self.assertIn("connect-src 'none'", host)
        self.assertIn("media-src 'none'", host)
        self.assertIn("frame-src 'none'", host)
        self.assertIn('guard task.request.url == url, task.request.httpMethod == "GET" else', host)
        self.assertIn('task.didFailWithError(URLError(.unsupportedURL)); return', host)
        self.assertIn('guard let list = list else { self.unavailable("rules-missing"); return }', host)
        self.assertIn('action.targetFrame?.isMainFrame == true && action.request.url == kind.url', host)
        self.assertIn('response.isForMainFrame && response.response.url == kind.url', host)
        self.assertIn('webViewWebContentProcessDidTerminate(_ webView: WKWebView) { unavailable("web-process-terminated") }', host)
        self.assertIn('guard guidedAppleHostProof, ready, !suspended, !hidden, call.arguments == nil', host)


if __name__ == "__main__":
    unittest.main()
