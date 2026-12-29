# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
from pathlib import Path
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('offline_codegen', Path(__file__).with_name('install-offline-codegen.py'))
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)


class OfflineCodegenTest(unittest.TestCase):
    def test_exact_separate_requirements(self):
        graph = json.loads(M.GRAPH.read_bytes())
        lock = json.loads(M.LOCK.read_bytes())
        bootstrap = M.requirements(graph, lock, 'bootstrap')
        codegen = M.requirements(graph, lock, 'codegen')
        self.assertEqual(len(bootstrap.splitlines()), 9)
        self.assertEqual(len(codegen.splitlines()), 2)
        self.assertIn('virtualenv==21.19.0 --hash=sha256:', bootstrap)
        self.assertIn('ply==3.11 --hash=sha256:', codegen)
        self.assertNotIn('ply==', bootstrap)
        self.assertNotIn('virtualenv==', codegen)
        graph['codegen']['installed'][0]['metadata']['version'] = '0.1'
        with self.assertRaises(ValueError):
            M.requirements(graph, lock, 'codegen')

    def test_offline_pip_flags_and_clean_environment(self):
        command = M.pip_command(Path('python.exe'), Path('pip.whl'), Path('wheels'), Path('locked.txt'))
        for flag in ('--isolated', '--no-index', '--no-deps', '--require-hashes',
                     '--only-binary=:all:', '--no-cache-dir', '-I', '-X', 'utf8'):
            self.assertIn(flag, command)
        with patch.dict(M.os.environ, {'PIP_INDEX_URL': 'ignored', 'PYTHONPATH': 'ignored',
                                      'VIRTUALENV_DOWNLOAD': 'ignored'}, clear=True):
            env = M.offline_environment()
        self.assertNotIn('PIP_INDEX_URL', env)
        self.assertNotIn('PYTHONPATH', env)
        self.assertNotIn('VIRTUALENV_DOWNLOAD', env)
        self.assertEqual(env['PIP_NO_INDEX'], '1')
        self.assertEqual(env['VIRTUALENV_NO_DOWNLOAD'], '1')
