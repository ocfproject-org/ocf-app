# SPDX-License-Identifier: Apache-2.0
"""Preserve the exact unpublished originals and the two reviewed Apple-only notes."""
import hashlib
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'packaging'))
import reviewed_release_fragments as review


class AppleUnpublishedFragmentAudit(unittest.TestCase):
    def test_exact_original_bytes_and_active_replacements(self):
        audit = json.loads((ROOT / 'release-notes/apple-parity-unpublished-fragment-audit.json').read_text())
        active = review.load(ROOT)
        rows = audit['fragments']
        self.assertEqual(len(rows), 13)
        self.assertEqual(len({r['original_filename'] for r in rows}), 13)
        mapping = audit['source_group_mapping']
        self.assertEqual(set(mapping), {'runtime', 'qualification'})
        for row in rows:
            self.assertNotIn(row['original_filename'], active)
            self.assertFalse((ROOT / review.FRAGMENTS / row['original_filename']).exists())
            self.assertEqual(row['original_file_text'], row['text'] + '\n')
            self.assertEqual(hashlib.sha256(row['original_file_text'].encode()).hexdigest(), row['source_sha256'])
            self.assertEqual(set(row['locales']), set(review.LOCALES))
            self.assertEqual({k: hashlib.sha256(v.encode()).hexdigest() for k, v in row['locales'].items()}, row['locale_text_sha256'])
            self.assertIn(row['group'], mapping)
        self.assertEqual(set(audit['replacement_review_records']), set(mapping.values()))
        for name, row in audit['replacement_review_records'].items():
            self.assertEqual(active[name], row)
            self.assertLessEqual(len(row['text']), 280)
        self.assertIn('Linux audio monitor', next(r['text'] for r in rows if r['original_filename']=='fix-held-apple-guided-practice-selection.txt'))
        self.assertIn('unqualified features stay disabled', active['feature-apple-parity-runtime.txt']['text'])
        self.assertIn('App Review still needs actual device and upgrade checks', active['install-apple-parity-qualification.txt']['text'])

    def test_preserve_history_and_platform_selection_boundaries(self):
        active=review.load(ROOT)
        self.assertEqual(active['fix-bounded-inapp-changelog.txt']['source_sha256'],'1df7d87596b16c9ca76e27d0e34a42cf236314867c8404ad18814e8c6fc709dd')
        picker=(ROOT/'lib/audio_sources/private_picker.dart').read_text()
        self.assertIn('(_privateSourcesBuild&&Platform.isAndroid)||desktopSourceTransportEnabled||(_appleSourcesBuild&&(Platform.isIOS||Platform.isMacOS))',picker)
        stillwater=(ROOT/'lib/stillwater_labs.dart').read_text()
        ready=stillwater.split('Future<void> _created(int id) async {',1)[1].split('// Only the marked hosted native proof',1)[0]
        self.assertIn('if (Platform.isIOS || Platform.isMacOS) {',ready)
        self.assertLess(ready.index('GuidedNativeReadyWindow(70)'),ready.index('final desktop = guidedDesktopPlatformAvailable;'))
        self.assertIn('stopwatch.elapsed < const Duration(seconds: 30)',ready)
        self.assertIn("await readyWindow.invoke(() => channel.invokeMethod<bool>('ready'))",ready)

if __name__=='__main__':unittest.main()
