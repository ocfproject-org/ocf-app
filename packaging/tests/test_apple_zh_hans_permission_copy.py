# SPDX-License-Identifier: Apache-2.0
"""Source-level registration of the exact Apple Chinese microphone purpose."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]

class AppleChinesePermission(unittest.TestCase):
    def test_exact_source_project_registration(self):
        expected = '只有当您选择录制以创建本地个人语音录音时，OCF 才会使用麦克风。除非您主动选择分享，否则录音会保留在此设备上。'
        for platform in ('ios', 'macos'):
            folder = ROOT / platform
            copy = (folder / 'Runner/zh-Hans.lproj/InfoPlist.strings').read_text()
            self.assertIn('"NSMicrophoneUsageDescription" = "' + expected + '";', copy)
            project = (folder / 'Runner.xcodeproj/project.pbxproj').read_text()
            self.assertEqual(project.count('F185E13A2F27000D00A0C0AA /* zh-Hans */'), 2)
            self.assertEqual(project.count('zh-Hans.lproj/InfoPlist.strings'), 1)
            self.assertIn('"zh-Hans",', project)
        rehearsal = (ROOT / 'packaging/apple/native-parity-rehearsal.sh').read_text()
        self.assertIn('for lang in en es pt-BR fr zh-Hans; do', rehearsal)
