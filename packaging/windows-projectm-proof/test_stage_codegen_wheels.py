# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
import subprocess
import tempfile
from pathlib import Path
import unittest

SPEC = importlib.util.spec_from_file_location('stage_codegen_wheels', Path(__file__).with_name('stage-codegen-wheels.py'))
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)


class StageCodegenWheelsTest(unittest.TestCase):
    def test_exact_graph_and_lock_are_bound(self):
        graph = json.loads(M.checked_source(M.GRAPH, M.GRAPH_SHA256))
        lock = json.loads(M.checked_source(M.LOCK, M.LOCK_SHA256))
        observed = {(x['metadata']['name'], x['metadata']['version'])
                    for g in graph.values() for x in g['installed']}
        self.assertEqual(observed, {(x['name'], x['version']) for x in lock['wheels']})
        self.assertEqual(len(observed), 10)
        with self.assertRaises(ValueError):
            M.checked_source(M.LOCK, '0' * 64)

    def test_only_exact_provider_wheel_is_admitted(self):
        row = {'file': 'fixture-1-py3-none-any.whl', 'sha256': 'a' * 64}
        candidate = {'filename': row['file'], 'packagetype': 'bdist_wheel',
                     'yanked': False, 'url': 'https://files.pythonhosted.org/packages/fixture/' + row['file'],
                     'digests': {'sha256': row['sha256']}, 'size': 300}
        self.assertEqual(M.choose_wheel(row, {'urls': [candidate]}), candidate)
        for replacement in ({'yanked': True}, {'url': 'https://example.invalid/' + row['file']},
                            {'digests': {'sha256': 'b' * 64}}, {'size': 0}):
            with self.assertRaises(ValueError):
                M.choose_wheel(row, {'urls': [dict(candidate, **replacement)]})

    def test_exact_inputs_survive_crlf_checkout(self):
        repo = Path(__file__).resolve().parents[2]
        sources = [M.LOCK.relative_to(repo), M.GRAPH.relative_to(repo)]
        # The ordinary package rehearsal runs this suite from a git archive,
        # so use a real disposable index populated from the exact source bytes.
        attributes = sources[0].parent / '.gitattributes'
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            fixture = root / 'index'
            output = root / 'checkout'
            fixture.mkdir()
            output.mkdir()
            subprocess.run(['git', '-C', str(fixture), 'init', '--quiet'], check=True)
            for source in [attributes, *sources]:
                target = fixture / source
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes((repo / source).read_bytes())
            subprocess.run(['git', '-C', str(fixture), '-c', 'core.autocrlf=false',
                            'add', '--', *[source.as_posix() for source in [attributes, *sources]]],
                           check=True)
            subprocess.run(['git', '-C', str(fixture), '-c', 'core.autocrlf=true',
                            'checkout-index', '--prefix=' + output.as_posix() + '/',
                            '--', *[source.as_posix() for source in sources]], check=True)
            for source, expected in ((sources[0], M.LOCK_SHA256), (sources[1], M.GRAPH_SHA256)):
                self.assertEqual(M.checked_source(output / source, expected), (repo / source).read_bytes())
