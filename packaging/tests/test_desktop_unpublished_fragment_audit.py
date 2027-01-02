# SPDX-License-Identifier: Apache-2.0
"""The detailed unpublished notes survive exact consolidation."""
import hashlib
import json
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'packaging'))
import reviewed_release_fragments as review


class DesktopUnpublishedFragmentAudit(unittest.TestCase):
    def test_original_exact_rows_and_active_replacements(self):
        audit = json.loads((ROOT / 'release-notes/desktop-parity-unpublished-fragment-audit.json').read_text())
        active = review.load(ROOT)
        rows = audit['fragments']
        self.assertEqual(len(rows), 42)
        self.assertEqual(len({r['original_filename'] for r in rows}), 42)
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
        for name, record in audit['replacement_review_records'].items():
            self.assertEqual(active[name], record)
        self.assertEqual(active['fix-bounded-inapp-changelog.txt']['source_sha256'], '1df7d87596b16c9ca76e27d0e34a42cf236314867c8404ad18814e8c6fc709dd')
