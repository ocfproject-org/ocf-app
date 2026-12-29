# SPDX-License-Identifier: Apache-2.0
import importlib
import json
import tempfile
import unittest
from pathlib import Path

from verify_prefix import EXPECTED, PACKAGE_NOTICES, manifest_files
review = importlib.import_module('review-source-inventory')


class SourceReviewInventory(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.witness = self.root / 'witness'
        self.witness.mkdir()
        self.source = 'a' * 40
        self.package = self.root / 'package-receipt.json'
        self.output = self.root / 'inventory.json'
        lock = json.loads((review.HERE / 'codegen-lock/wheel-lock.json').read_bytes())
        self.tools = {'offline-codegen/python-3.14.2-embed-amd64.zip',
                      *('offline-codegen/wheelhouse/' + row['file'] for row in lock['wheels'])}
        self.required = (review.SOURCE_ARCHIVES | review.RECIPES | review.EVIDENCE | self.tools |
                         {name.replace('licenses/', 'notices/', 1) for name in PACKAGE_NOTICES})
        for path in self.required | {'notices/SOIL2-source-notices/SOIL2.h',
                                    'notices/ANGLE-source-notices/' + 'b' * 64 + '.txt'}:
            self.add(path)
        self.reseal()

    def tearDown(self):
        self.tmp.cleanup()

    def add(self, name):
        path = self.witness / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b'fixture only')

    def reseal(self):
        receipt = {'schema': 1, 'status': 'held-source-witness-only', 'distribution_authorized': False,
                   'app_revision': self.source, 'prefix_receipt_sha256': '1' * 64,
                   'offline_codegen_receipt_sha256': '2' * 64,
                   **{key: EXPECTED[key] for key in ('projectm', 'evaluator', 'registry')},
                   'chromium_zlib': review.COLLECT.CHROMIUM_ZLIB,
                   'download_sha512': review.COLLECT.DOWNLOADS, 'files': manifest_files(self.witness)}
        raw = json.dumps(receipt).encode()
        (self.witness / 'receipt.json').write_bytes(raw)
        self.package.write_text(json.dumps({'schema': 1, 'status': 'held-package-rehearsal-only',
            'distribution_authorized': False, 'source': self.source, 'version': '0.1.0-alpha.355+60002',
            'source_witness': review.sha(raw), 'prefix_receipt': '1' * 64,
            'offline_codegen_receipt_sha256': '2' * 64, 'zip_sha256': '3' * 64}))

    def run_review(self):
        return review.review(self.witness, self.package, self.source, self.output)

    def test_partition_exact_identity_and_no_artifact_bytes(self):
        result = self.run_review()
        self.assertEqual(set(result['groups']['build_tool_binaries']), self.tools)
        self.assertEqual(set(result['groups']['original_sources']), review.SOURCE_ARCHIVES)
        self.assertEqual(sum(map(len, result['groups'].values())), result['files'])
        self.assertFalse(result['distribution_authorized'])
        self.assertNotIn('fixture only', self.output.read_text())
        self.assertNotIn(str(self.root), self.output.read_text())
        with self.assertRaises(FileExistsError):
            self.run_review()

    def test_changed_source_noticed(self):
        (self.witness / 'projectm-original.tar').write_text('unverified change')
        with self.assertRaises(ValueError):
            self.run_review()
        self.assertFalse(self.output.exists())

    def test_resealed_extra_or_missing_rejected(self):
        self.add('private-notes.txt')
        self.reseal()
        with self.assertRaisesRegex(ValueError, 'Unexpected'):
            self.run_review()
        (self.witness / 'private-notes.txt').unlink()
        (self.witness / 'projectm-original.tar').unlink()
        self.reseal()
        with self.assertRaisesRegex(ValueError, 'Required'):
            self.run_review()
        self.assertFalse(self.output.exists())

    def test_unlisted_actual_member_rejected_before_hashing(self):
        self.add('unlisted.txt')
        from unittest.mock import patch
        with patch.object(review, 'manifest_files', side_effect=AssertionError('unexpected hash')):
            with self.assertRaisesRegex(ValueError, 'inventory differs'):
                self.run_review()
        self.assertFalse(self.output.exists())

    def test_wrong_source_or_authority_rejected(self):
        r = json.loads(self.package.read_text())
        r['source'] = 'b' * 40
        self.package.write_text(json.dumps(r))
        with self.assertRaises(ValueError):
            self.run_review()
        r['source'] = self.source
        r['distribution_authorized'] = True
        self.package.write_text(json.dumps(r))
        with self.assertRaises(ValueError):
            self.run_review()
