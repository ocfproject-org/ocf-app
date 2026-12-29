# SPDX-License-Identifier: Apache-2.0
import hashlib
import importlib
import io
from pathlib import Path
import tarfile
import tempfile
import unittest

M = importlib.import_module('augment-package-notices')


class ExactNoticeTest(unittest.TestCase):
    def test_exact_archive_member_and_duplicate_rejection(self):
        with tempfile.TemporaryDirectory() as temp:
            archive = Path(temp) / 'fixture.tar.gz'
            for repeat in (False, True):
                with tarfile.open(archive, 'w:gz') as stream:
                    for name in ['source/api/GL/wglext.h'] * (2 if repeat else 1):
                        item = tarfile.TarInfo(name)
                        content = b'synthetic Khronos fixture'
                        item.size = len(content)
                        stream.addfile(item, io.BytesIO(content))
                if repeat:
                    with self.assertRaisesRegex(ValueError, 'duplicate'):
                        M.exact_archive_member(archive, 'api/GL/wglext.h')
                else:
                    self.assertEqual(M.exact_archive_member(archive, 'api/GL/wglext.h'), b'synthetic Khronos fixture')
                    with self.assertRaisesRegex(ValueError, 'Missing'):
                        M.exact_archive_member(archive, 'api/GL/missing.h')

    def test_mit_text_exact_receipt(self):
        self.assertEqual(hashlib.sha256(M.WGL_MIT).hexdigest(),
                         M.EMBEDDED_ANGLE_NOTICES['licenses/ANGLE-embedded-source-notices/wglext-MIT.txt'])
        self.assertIn(b'Copyright 2013-2026 The Khronos Group Inc.', M.WGL_MIT)


if __name__ == '__main__':
    unittest.main()
