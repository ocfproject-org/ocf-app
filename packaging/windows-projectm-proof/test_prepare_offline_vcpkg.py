# SPDX-License-Identifier: Apache-2.0
import hashlib
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('offline_vcpkg', Path(__file__).with_name('prepare-offline-vcpkg.py'))
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)


class PatchOfflineVcpkgTest(unittest.TestCase):
    def test_narrow_insertion_and_exact_guard(self):
        original = ('begin\r\n' + M.ANCHOR + '\r\nend\r\n').encode()
        with patch.object(M, 'HELPER_SHA256', hashlib.sha256(original).hexdigest()):
            result = M.patch_helper(original, Path('vcpkg'), Path('locked wheels'), Path('installer.py'))
            self.assertTrue(result.startswith(original[:-5]))
            self.assertTrue(result.endswith(b'end\r\n'))
            self.assertIn(b'--wheelhouse "locked wheels"', result)
            self.assertIn(b'NOT "${PORT}" STREQUAL "angle"', result)
            self.assertIn(b'NOT "${arg_PACKAGES}" STREQUAL "ply"', result)
            self.assertIn(b'return()', result)
            with self.assertRaises(ValueError):
                M.patch_helper(original + b'changed', Path('vcpkg'), Path('wheels'), Path('installer.py'))
        with self.assertRaises(ValueError):
            M.literal(Path('bad;path'))
