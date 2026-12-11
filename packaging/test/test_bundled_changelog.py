# SPDX-License-Identifier: Apache-2.0
import io
from pathlib import Path
import sys
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from bundled_changelog import ASSET, verify_archive, verify_notes

VERSION = '0.1.0-alpha.128'
NOTES = f'## {VERSION} — private preview\n\n- Play a named session.\n'


class BundledChangelogTest(unittest.TestCase):
    def test_exact_version(self):
        verify_notes((NOTES + '\n## 0.1.0-alpha.101\n\n- Older notes.\n').encode(), VERSION)

    def test_rejects_stale_empty_and_duplicate_sections(self):
        for text in ('## 0.1.0-alpha.101\n- Stale.\n', f'## {VERSION}\n',
                     f'## {VERSION}0\n- Wrong version.\n', NOTES * 2):
            with self.subTest(text=text), self.assertRaises(ValueError):
                verify_notes(text.encode(), VERSION)

    def test_reads_the_packaged_asset(self):
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, 'w') as out:
            out.writestr(ASSET, NOTES)
        with zipfile.ZipFile(buffer) as archive:
            verify_archive(archive, VERSION)
            with self.assertRaises(ValueError):
                verify_archive(archive, VERSION, 'CHANGELOG.md')
