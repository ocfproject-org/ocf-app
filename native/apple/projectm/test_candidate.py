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
            self.assertNotIn("OCF_LABS_CONTINUOUS_ANALYSIS=ON", (root / FILES[2]).read_text())
            self.assertIn("build_mac_candidate.sh", (root / FILES[1]).read_text())
            with self.assertRaises(RuntimeError):
                prepare_runner.prepare(root)
        for name in FILES:
            self.assertEqual((ROOT / name).read_bytes(), before[name])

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
