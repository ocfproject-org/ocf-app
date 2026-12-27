# SPDX-License-Identifier: Apache-2.0
"""Credential-free product/source invariants; actual Xcode/remote gates are separate."""
import hashlib
import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import unittest
import wave
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[3]
PRODUCT = ROOT / "tvos/product"
LOCALES = {"en-US", "es", "pt-BR", "fr", "zh-Hans"}


class TVProductTests(unittest.TestCase):
    def test_full_copy_parity_and_required_captions(self):
        copy = json.loads((PRODUCT / "Resources/Copy.json").read_text())
        self.assertEqual(set(copy), LOCALES)
        keys = set(copy["en-US"])
        for language, data in copy.items():
            self.assertEqual(set(data), keys, language)
            self.assertTrue(all(isinstance(value, str) and value.strip() for value in data.values()))
        source = (PRODUCT / "OCFTVProduct.swift").read_text() + (PRODUCT / "TVPlayback.swift").read_text()
        for key in set(re.findall(r'copy\["([A-Za-z0-9]+)"\]', source)):
            self.assertIn(key, keys)
        self.assertTrue({"caption0", "caption20", "caption40", "caption55", "playing", "paused", "stopped", "finished", "failed", "ready", "seeking", "on", "off"} <= keys)
        self.assertIn("no spoken narration", copy["en-US"]["lessonScope"].lower())
        # Locale parity includes new product scope, not English hidden in captions.
        for language in LOCALES - {"en-US"}:
            for key in ("caption0", "caption20", "caption40", "caption55", "lessonScope"):
                self.assertNotEqual(copy[language][key], copy["en-US"][key])

    def test_exact_generated_guides_and_nonmusical_marker(self):
        subprocess.run([sys.executable, str(PRODUCT / "generate_resources.py"), "--check"], check=True)
        guide = json.loads((PRODUCT / "Resources/Guide.json").read_text())
        self.assertEqual(set(guide), LOCALES)
        ids = [row["id"] for row in guide["en-US"]]
        for language, rows in guide.items():
            self.assertEqual([row["id"] for row in rows], ids, language)
            self.assertTrue(all(row["title"] and row["text"] for row in rows))
        cue = PRODUCT / "Resources/SettleCue.wav"
        self.assertEqual(hashlib.sha256(cue.read_bytes()).hexdigest(), "3f138afe11979b22a543195103bdcf809604808e330087293cf3cfde4411a0a6")
        with wave.open(str(cue)) as reader:
            self.assertEqual((reader.getnchannels(), reader.getsampwidth(), reader.getframerate(), reader.getnframes()), (2, 2, 48000, 12000))

    def test_separate_product_identity_and_native_source_contract(self):
        info = plistlib.loads((PRODUCT / "Info.plist").read_bytes())
        self.assertEqual(info["UIDeviceFamily"], [3])
        self.assertEqual(info["CFBundleIdentifier"], "$(PRODUCT_BUNDLE_IDENTIFIER)")
        project = (PRODUCT / "OCFTVProduct.xcodeproj/project.pbxproj").read_text()
        self.assertIn("PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocf.tvos.development;", project)
        self.assertIn("com.apple.product-type.bundle.ui-testing", project)
        self.assertIn("SDKROOT = appletvos;", project)
        self.assertIn("CODE_SIGNING_ALLOWED = NO;", project)
        self.assertNotIn("DEVELOPMENT_TEAM", project)
        self.assertNotIn("PROVISIONING_PROFILE", project)
        self.assertEqual(project.count("COMPRESS_PNG_FILES = NO; STRIP_PNG_TEXT = NO;"), 2)
        self.assertNotIn("org.ocfproject.ocf;", project)
        # Every checked-in project file reference resolves; no stale asset path.
        for path in re.findall(r'lastKnownFileType = [^;]+; path = "([^"]+)";', project):
            self.assertTrue((PRODUCT / path).is_file(), path)
        scheme = ET.parse(PRODUCT / "OCFTVProduct.xcodeproj/xcshareddata/xcschemes/OCFTVProduct.xcscheme")
        self.assertEqual(len(scheme.findall("./TestAction/Testables/TestableReference")), 1)
        self.assertTrue(all(node.attrib["buildForArchiving"] == "NO" for node in scheme.findall(".//BuildActionEntry")))
        playback = (PRODUCT / "TVPlayback.swift").read_text()
        self.assertIn("static let duration = 60.0", playback)
        self.assertIn("static let cueSeconds: [UInt64] = [20, 40, 55]", playback)
        for symbol in ("ocf_play_timeline_v2", "ocf_timeline_elapsed", "ocf_timeline_duration", "ocf_master", "ocf_pause", "ocf_resume", "ocf_timeline_seek", "ocf_stop"):
            self.assertIn(symbol, playback)
        self.assertNotIn("AVAudioPlayer", playback)
        ui = (PRODUCT / "OCFTVProduct.swift").read_text()
        self.assertIn(".onPlayPauseCommand", ui)
        self.assertIn("@FocusState", ui)
        self.assertIn("@AppStorage(\"ocftv.reducedMotion\")", ui)
        self.assertIn("UIApplication.shared.isIdleTimerDisabled = false", ui)
        self.assertIn("accessibilityReduceMotion", ui)
        self.assertNotIn("URLSession", ui)

    def test_evidence_only_native_remote_gate(self):
        script = (ROOT / "packaging/apple/tvos-product-rehearsal.sh").read_text()
        workflow = (ROOT / ".github/workflows/apple-tvos-product-rehearsal.yml").read_text()
        self.assertIn("for sdk_name in appletvos appletvsimulator", script)
        self.assertIn("vtool -show-build", script)
        self.assertIn("-destination \"platform=tvOS Simulator,id=$device\"", script)
        self.assertIn("simctl delete", script)
        self.assertIn('r["passedTests"] == 3', script)
        self.assertIn("/ocf-tvos-product/evidence", workflow)
        self.assertIn("github.event.pull_request.head.sha", workflow)
        self.assertIn("contents: read", workflow)
        self.assertIn("persist-credentials: false", workflow)
        for forbidden in ("secrets.", "environment:", "contents: write", "id-token: write", "workflow_dispatch"):
            self.assertNotIn(forbidden, workflow)
        for forbidden in ("codesign ", "notarytool ", "altool ", "xcodebuild -exportArchive"):
            self.assertNotIn(forbidden, script)
        remote = (PRODUCT / "Tests/TVRemoteTests.swift").read_text()
        self.assertIn("XCUIRemote.shared", remote)
        self.assertIn("hasFocus", remote)
        for press in (".playPause", ".right", ".select", ".menu"):
            self.assertIn("remote.press(" + press, remote)
        self.assertIn("Paused native clock must not advance", remote)
        self.assertIn("Reduced-motion choice must survive process restart", remote)


if __name__ == "__main__":
    unittest.main()
