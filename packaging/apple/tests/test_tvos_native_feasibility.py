# SPDX-License-Identifier: Apache-2.0
"""The separate native tvOS QA proof must never become a Store release path."""
from pathlib import Path
import plistlib
import unittest

ROOT = Path(__file__).resolve().parents[3]


class TelevisionNativeFeasibilityTests(unittest.TestCase):
    def test_independent_simulator_only_bundle(self):
        info = plistlib.loads((ROOT / "tvos/qa/Info.plist").read_bytes())
        self.assertEqual(info["CFBundleIdentifier"], "org.ocfproject.ocf.tvos.qa")
        self.assertEqual(info["CFBundleSupportedPlatforms"], ["AppleTVSimulator"])
        self.assertEqual(info["UIDeviceFamily"], [3])

    def test_device_and_simulator_sdk_proof_without_signing_or_upload(self):
        script = (ROOT / "packaging/apple/tvos-native-feasibility.sh").read_text()
        self.assertIn("for sdk_name in appletvos appletvsimulator", script)
        self.assertIn("-DCMAKE_SYSTEM_NAME=tvOS", script)
        self.assertIn("libocf_engine.a", script)
        self.assertIn("vtool -show-build", script)
        self.assertIn("simctl install", script)
        self.assertIn("simctl delete", script)
        self.assertNotIn("codesign ", script)
        self.assertNotIn("notarytool ", script)
        self.assertNotIn("altool ", script)
        workflow = (ROOT / ".github/workflows/apple-tvos-native-feasibility.yml").read_text()
        self.assertIn("contents: read", workflow)
        self.assertIn("persist-credentials: false", workflow)
        self.assertIn("github.event.pull_request.head.sha", workflow)
        self.assertIn("/ocf-tvos-qa/evidence", workflow)
        self.assertNotIn("environment:", workflow)
        self.assertNotIn("secrets.", workflow)
        self.assertNotIn("contents: write", workflow)

    def test_existing_ios_and_macos_targets_are_not_replaced(self):
        cmake = (ROOT / "native/CMakeLists.txt").read_text()
        self.assertIn('CMAKE_SYSTEM_NAME STREQUAL "iOS" OR CMAKE_SYSTEM_NAME STREQUAL "tvOS"', cmake)
        ios = (ROOT / "ios/Runner.xcodeproj/project.pbxproj").read_text()
        self.assertIn("SDKROOT = iphoneos;", ios)
        self.assertNotIn("SDKROOT = appletvos;", ios)


if __name__ == "__main__":
    unittest.main()
