# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('capture_native_codegen', Path(__file__).with_name('capture-native-codegen.py'))
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)


class NativeCodegenIdentityTest(unittest.TestCase):
    def fixture(self):
        base = dict(executable='base/python.exe', base_executable='base/python.exe', prefix='base', base_prefix='base', system='Windows', machine='AMD64', python='3.12.8')
        actual = dict(base, executable='venv/Scripts/python.exe', prefix='venv')
        return actual, base

    def test_distinct_actual_virtualenv(self):
        actual, base = self.fixture()
        with patch.object(M, 'equal_path', side_effect=lambda first, second: first == second):
            M.validate_identity('venv/Scripts/python.exe', 'base/python.exe', actual, base)

    def test_identity_diagnostic_only_fixed_labels(self):
        actual, base = self.fixture()
        actual['base_prefix'] = 'private-host-path'
        with patch.object(M, 'equal_path', side_effect=lambda first, second: first == second):
            with self.assertRaisesRegex(ValueError, '^Codegen virtual environment identity mismatch: base-prefix-agreement$'):
                M.validate_identity('venv/Scripts/python.exe', 'base/python.exe', actual, base)

    def test_wrong_cpu_version_or_base_rejected(self):
        for key, bad in [('machine', 'ARM64'), ('python', '3.13.1'), ('base_executable', 'unrelated/python.exe'), ('prefix', 'base')]:
            actual, base = self.fixture()
            actual[key] = bad
            with patch.object(M, 'equal_path', side_effect=lambda first, second: first == second), self.assertRaises(ValueError):
                M.validate_identity('venv/Scripts/python.exe', 'base/python.exe', actual, base)
