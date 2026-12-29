# SPDX-License-Identifier: Apache-2.0
import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest
import zipfile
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

    def test_copied_runtime_proof_only_for_single_prefix_mismatch(self):
        actual, base = self.fixture()
        actual['base_prefix'] = 'venv/Scripts'
        with patch.object(M, 'equal_path', side_effect=lambda first, second: first == second):
            M.validate_identity('venv/Scripts/python.exe', 'base/python.exe', actual, base,
                                copied_runtime_proof=lambda: True)
            with self.assertRaises(ValueError):
                M.validate_identity('venv/Scripts/python.exe', 'base/python.exe', actual, base,
                                    copied_runtime_proof=lambda: False)
            actual['python'] = '3.13.1'
            with self.assertRaises(ValueError):
                M.validate_identity('venv/Scripts/python.exe', 'base/python.exe', actual, base,
                                    copied_runtime_proof=lambda: True)

    def test_pinned_copied_runtime_requires_config_and_all_bytes(self):
        with tempfile.TemporaryDirectory() as temp:
            vcpkg = Path(temp)
            expected = vcpkg / 'downloads/tools/python/python-3.14.2-x64-1'
            expected.mkdir(parents=True)
            bootstrap = expected / 'python.exe'
            root = vcpkg / 'buildtrees/angle/venv'
            scripts = root / 'Scripts'
            scripts.mkdir(parents=True)
            codegen = scripts / 'python.exe'
            archive = vcpkg / 'downloads/python-3.14.2-embed-amd64.zip'
            with zipfile.ZipFile(archive, 'w') as source:
                for member in ('python.exe', 'python314.dll', 'python314.zip'):
                    payload = member.encode()
                    source.writestr(member, payload)
                    (expected / member).write_bytes(payload)
                    if member != 'python.exe':
                        (scripts / member).write_bytes(payload)
            config = root / 'pyvenv.cfg'
            valid = (f'home = {expected}\nbase-executable = {bootstrap}\n'
                     f'base-prefix = {expected}\ninclude-system-site-packages = false\n')
            config.write_text(valid)
            actual = dict(base_prefix=str(scripts), python='3.14.2')
            base = dict(prefix=str(expected), python='3.14.2')
            with patch.object(M, 'EMBED_ARCHIVE_SHA512', hashlib.sha512(archive.read_bytes()).hexdigest()):
                self.assertTrue(M.verify_copied_embedded_runtime(vcpkg, root, codegen, bootstrap, actual, base))
                config.write_text(valid.replace('false', 'true'))
                with self.assertRaisesRegex(ValueError, 'config-isolation'):
                    M.verify_copied_embedded_runtime(vcpkg, root, codegen, bootstrap, actual, base)
                config.write_text(valid)
                (scripts / 'python314.zip').write_bytes(b'tampered')
                with self.assertRaisesRegex(ValueError, 'byte mismatch'):
                    M.verify_copied_embedded_runtime(vcpkg, root, codegen, bootstrap, actual, base)

    def test_inspection_commands_use_explicit_utf8_in_isolated_mode(self):
        with tempfile.TemporaryDirectory() as temp:
            out = Path(temp) / 'inspection.json'
            with patch.object(M.subprocess, 'run') as run:
                M.inspect_environment(Path('exact/python.exe'), out)
                commands = [call.args[0] for call in run.call_args_list]
                self.assertEqual(commands, [
                    [str(Path('exact/python.exe')), '-I', '-X', 'utf8', '-m', 'pip', 'check'],
                    [str(Path('exact/python.exe')), '-I', '-X', 'utf8', '-m', 'pip', 'inspect', '--local'],
                ])
                self.assertTrue(out.is_file())
