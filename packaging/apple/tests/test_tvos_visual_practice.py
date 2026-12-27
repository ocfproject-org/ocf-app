# SPDX-License-Identifier: Apache-2.0
"""Source gates, with the same Swift model executable when compiler exists."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[3]
PRODUCT = ROOT / 'tvos/product'


class VisualPracticeTests(unittest.TestCase):
    def test_visual_selection_is_current_public_source_in_all_locales(self):
        clock = (PRODUCT / 'TVVisualClock.swift').read_text()
        expected = re.findall(r'"(OCF-CMD-[A-Z0-9-]+)"', clock)
        self.assertEqual(expected, ['OCF-CMD-FND-002-PRIMARY', 'OCF-CMD-FND-004-PRIMARY', 'OCF-CMD-FND-005-PRIMARY'])
        pack = json.loads((PRODUCT / 'Resources/Catalog.json').read_text())
        for locale, data in pack['locales'].items():
            commands = {row['id']: row for f in data['functions'] for row in f['commands']}
            for key in expected:
                row = commands[key]
                self.assertTrue(row['primary'] and row['status'] == 'documented' and row['steps'], (locale, key))
        self.assertIn('$0.status == "documented"', clock)
        self.assertIn('guard let pack else { return nil }', clock)

    def test_visual_overlay_does_not_mutate_audio(self):
        view = (PRODUCT / 'TVVisualPracticeView.swift').read_text()
        clock = (PRODUCT / 'TVVisualClock.swift').read_text()
        parent = (PRODUCT / 'OCFTVProduct.swift').read_text()
        for token in ('ocf_', 'TVPlayback', 'AVAudio', 'URLSession', 'AVPlayer', 'http://', 'https://'):
            self.assertNotIn(token, view + clock)
        overlay = parent.split('if visualPresented {', 1)[1].split('} else { switch page', 1)[0]
        self.assertNotIn('player.', overlay)
        self.assertIn('audioStatus: page == .lesson ? status : nil', overlay)
        for identifier in ('openVisualPractice', 'lessonVisualPractice'):
            self.assertIn(f'identifier: "{identifier}") {{ visualPresented = true }}', parent)
        self.assertIn('ProcessInfo.processInfo.systemUptime', view)
        self.assertIn('appReduceMotion', view)
        self.assertIn('systemReduceMotion', view)
        self.assertIn('clock.pause(now: now', view)
        self.assertIn('ignoresSafeArea()', view)
        self.assertIn('static let minutes = [5, 10, 20, 30]', clock)
        self.assertIn('step = min(steps.count - 1, step + 1)', view)
        self.assertNotIn('step = Int(clock', view)
        for preference in ('visualMinutes', 'visualRepeat', 'visualStatic', 'visualExpanded', 'visualCommandID'):
            self.assertIn(f'@AppStorage("ocftv.{preference}")', view)

    def test_visual_copy_and_native_evidence_gates(self):
        copy = json.loads((PRODUCT / 'Resources/Copy.json').read_text())
        view = (PRODUCT / 'TVVisualPracticeView.swift').read_text()
        keys = set(re.findall(r'copy\["(visual[A-Za-z]+)"\]', view)) | {'visualCompact', 'visualExpand', 'visualTitle'}
        self.assertGreaterEqual(len(keys), 16)
        for locale, data in copy.items():
            for key in keys:
                self.assertTrue(data[key].strip(), (locale, key))
                if locale != 'en-US': self.assertNotEqual(data[key], copy['en-US'][key], (locale, key))
        self.assertIn('Never hold your breath for the timer', copy['en-US']['visualManual'])
        script = (ROOT / 'packaging/apple/tvos-product-rehearsal.sh').read_text()
        self.assertIn('visual-clock-test.txt', script)
        self.assertIn('r["passedTests"] == 4', script)
        for route in ('visual-practice-manual-en-US', 'visual-practice-fullscreen-en-US', 'visual-practice-audio-independent-en-US'):
            self.assertIn(route, script)
        workflow = (ROOT / '.github/workflows/apple-tvos-product-rehearsal.yml').read_text()
        # The reviewed catalog gate passed and its exact source merged to main.
        # Admit only this same-repository development branch when it targets main.
        self.assertIn("(github.head_ref == 'supervisor/tvos-visual-practice-20261227' && github.base_ref == 'main')", workflow)
        self.assertIn("github.repository == 'ocfproject-org/ocf-app' && github.event.pull_request.head.repo.full_name == github.repository", workflow)
        self.assertIn("needs: product-source", workflow)
        self.assertIn("REVIEWED_HEAD: ${{ github.event.pull_request.head.sha }}", workflow)
        self.assertIn('test "$(git rev-parse HEAD)" = "$REVIEWED_HEAD"', workflow)

    @unittest.skipUnless(shutil.which('swiftc'), 'Swift compiler not available; native rehearsal requires same harness')
    def test_actual_production_clock_and_selection_model(self):
        with tempfile.TemporaryDirectory(prefix='ocf-tv-visual-clock-') as directory:
            runner = Path(directory) / 'visual-clock'
            subprocess.run(['swiftc', str(PRODUCT / 'TVContent.swift'), str(PRODUCT / 'TVVisualClock.swift'),
                            str(PRODUCT / 'Tests/Clock/main.swift'), '-o', str(runner)], check=True)
            result = subprocess.run([str(runner), str(PRODUCT / 'Resources/Catalog.json')], check=True, text=True, capture_output=True)
            self.assertIn('PASS independent monotonic visual timer', result.stdout)


if __name__ == '__main__':
    unittest.main()
