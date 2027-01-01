# SPDX-License-Identifier: Apache-2.0
"""Portable source-admission checks; no Apple SDK, playback or signing."""
from pathlib import Path
import shutil
import tempfile
import unittest
import prepare_runner

ROOT = Path(__file__).resolve().parents[3]
FILES = (
    "macos/Runner/MainFlutterWindow.swift",
    "macos/Runner.xcodeproj/project.pbxproj",
    "packaging/build-apple-audio.sh",
    "lib/labs_projectm_session.dart",
    "lib/main.dart",
    "lib/labs_measured_stereo.dart",
    "macos/Runner/DebugProfile.entitlements",
)


class CandidateTest(unittest.TestCase):
    def fixture(self, directory):
        path = Path(directory)
        for name in FILES:
            (path / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, path / name)
        return path

    def test_disposable_source_bindings(self):
        before = {name: (ROOT / name).read_bytes() for name in FILES}
        with tempfile.TemporaryDirectory() as tmp:
            root = self.fixture(tmp)
            (root / ".ocf-mac-projectm-disposable").touch()
            prepare_runner.prepare(root)
            visual = (root / "lib/labs_projectm_session.dart").read_text()
            main = (root / "lib/main.dart").read_text()
            self.assertIn("macProjectMProofEnabled && hasMacProofBackend", visual)
            self.assertIn("Platform.isMacOS && macProjectMProofAvailable", main)
            self.assertIn("hasAudioEngine &&", visual)
            self.assertIn("hasPlayback;", visual)
            self.assertEqual((root / FILES[0]).read_text().count("OcfMacProjectMBridge(registrar:"), 1)
            self.assertIn("OCF_LABS_VISUAL_AUDIO=ON", (root / FILES[2]).read_text())
            self.assertIn("OCF_LABS_CONTINUOUS_ANALYSIS=ON", (root / FILES[2]).read_text())
            self.assertIn("OCF_MAC_PROJECTM_ANALYSIS_PROOF", (root / FILES[5]).read_text())
            self.assertIn("com.apple.security.network.client", (root / FILES[6]).read_text())
            self.assertIn("build_mac_candidate.sh", (root / FILES[1]).read_text())
            with self.assertRaises(RuntimeError):
                prepare_runner.prepare(root)
        for name in FILES:
            self.assertEqual((ROOT / name).read_bytes(), before[name])

    def test_original_pack_and_native_selection_contract(self):
        import hashlib
        directory = Path(__file__).resolve().parent
        pack = (directory / "OcfOriginalPack.swift").read_bytes()
        self.assertEqual(hashlib.sha256(pack).hexdigest(), "2dba5476d8f3c803f9a38630ed1f490f1be00342a1953e67a39647999c3ed9d9")
        bridge = (directory / "OcfMacProjectMBridge.swift").read_text()
        renderer = (directory / "OcfMacProjectMRenderer.mm").read_text()
        route = (directory / "product-route.dart.in").read_text()
        for token in ("Platform.isMacOS", "beforePCM + 8*512", "selectedSequence + 8",
                      "List<int>.generate(552", "continuousIntelProof=true", "visualizer-private"):
            self.assertIn(token,route)
        for token in ("consent.accepted()", "pack.resolve(name)", "proofSetPackPreset",
                      "session.presentedOriginal", "active == nil && !closing",
                      "acceptedPCMFrames", "proofFrame"):
            self.assertIn(token, bridge)
        for token in ("projectm_load_preset_file", "restoreEquationContinuations",
                      "projectm_set_texture_search_paths", "fs::symlink_status", "crc32"):
            self.assertIn(token, renderer)

    def test_reject_checkout_or_missing_marker(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = self.fixture(tmp)
            with self.assertRaisesRegex(RuntimeError, "marker"):
                prepare_runner.prepare(root)
            (root / ".ocf-mac-projectm-disposable").touch()
            (root / ".git").mkdir()
            with self.assertRaisesRegex(RuntimeError, "Git checkout"):
                prepare_runner.prepare(root)


if __name__ == "__main__":
    unittest.main()
