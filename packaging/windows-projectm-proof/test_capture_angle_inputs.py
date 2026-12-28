# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location('capture_angle_inputs', Path(__file__).with_name('capture-angle-inputs.py'))
M = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M)


class CaptureAngleInputsTest(unittest.TestCase):
    def test_deps_groups_include_missing_and_stale_evidence(self):
        groups = M.dependency_groups([
            'CMakeFiles\\a.obj: #deps 2, deps mtime 124 (VALID)',
            '    D:\\src\\a.cc', '    D:\\src\\dep.h', '',
            'CMakeFiles/b.obj: #deps 1, deps mtime 125 (STALE)',
            '    D:\\src\\b.cc'])
        self.assertEqual(groups['CMakeFiles/a.obj']['count'], 2)
        self.assertEqual(groups['CMakeFiles/b.obj']['state'], 'STALE')
        with self.assertRaises(ValueError):
            M.dependency_groups(['a.obj: #deps 2, deps mtime 124 (VALID)', '    x'])
        with self.assertRaises(ValueError):
            M.dependency_groups(['a.obj: #deps 0, deps mtime 124 (VALID)',
                                 'a.obj: #deps 0, deps mtime 124 (VALID)'])

    def test_system_library_classification_requires_verified_root_and_shape(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            sdk, vs = root / 'sdk', root / 'vs'
            library = sdk / 'Lib/10.0.26100.0/um/x64/dxgi.lib'
            compiler = vs / 'VC/Tools/MSVC/14.50.35717/lib/x64/legacy.lib'
            for file in (library, compiler):
                file.parent.mkdir(parents=True)
                file.write_bytes(b'synthetic library fixture')
            self.assertEqual(M.classify_system_library(library, sdk, vs),
                            ('windows-sdk-library', 'Lib/10.0.26100.0/um/x64/dxgi.lib', M.digest(library)))
            self.assertEqual(M.classify_system_library(compiler, sdk, vs),
                            ('msvc-toolchain-library', 'VC/Tools/MSVC/14.50.35717/lib/x64/legacy.lib', M.digest(compiler)))
            unknown = root / 'outside/lib/x64/dxgi.lib'
            unknown.parent.mkdir(parents=True)
            unknown.write_bytes(b'outside')
            self.assertIsNone(M.classify_system_library(unknown, sdk, vs))
            bad = sdk / 'Lib/10.0.26100.0/um/x86/dxgi.lib'
            bad.parent.mkdir(parents=True)
            bad.write_bytes(b'wrong architecture')
            self.assertIsNone(M.classify_system_library(bad, sdk, vs))
            self.assertIsNone(M.classify_system_library(library.with_name('missing.lib'), sdk, vs))

    @unittest.skipUnless(os.name != 'nt' and all(shutil.which(x) for x in ('cmake', 'ninja', 'cc')),
                         'Actual disposable Ninja fixture requires POSIX C compiler')
    def test_actual_transitive_source_and_header_with_staged_binary(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            src, build, stage = root / 'src', root / 'build', root / 'stage'
            dep = src / 'third_party' / 'fixture'
            dep.mkdir(parents=True)
            stage.mkdir()
            (src / 'CMakeLists.txt').write_text(
                'cmake_minimum_required(VERSION 3.20)\nproject(fixture C)\n'
                'add_library(dep STATIC third_party/fixture/dep.c)\n'
                'set_target_properties(dep PROPERTIES POSITION_INDEPENDENT_CODE ON)\n'
                'add_library(renderer SHARED renderer.c)\n'
                'target_link_libraries(renderer PRIVATE dep)\n', encoding='utf-8')
            (dep / 'header.h').write_text('#define VALUE 42\n', encoding='utf-8')
            (dep / 'dep.c').write_text('#include "header.h"\nint dep(void){return VALUE;}\n', encoding='utf-8')
            (src / 'renderer.c').write_text('int dep(void); int renderer(void){return dep();}\n', encoding='utf-8')
            subprocess.run(['cmake', '-G', 'Ninja', '-S', str(src), '-B', str(build)],
                           check=True, stdout=subprocess.DEVNULL)
            subprocess.run(['cmake', '--build', str(build), '--parallel', '2'],
                           check=True, stdout=subprocess.DEVNULL)
            candidate = next(build.glob('librenderer.*'))
            shutil.copyfile(candidate, stage / candidate.name)
            result = M.capture(Path(shutil.which('ninja')), build, src, root, stage, (candidate.name,))
            target = result['targets'][candidate.name]
            self.assertEqual(target['reachable_objects'], 2)
            self.assertEqual(target['missing_compiler_deps'], 0)
            self.assertEqual(target['stale_compiler_deps'], 0)
            self.assertEqual(set(target['source_files']),
                             {'renderer.c', 'third_party/fixture/dep.c', 'third_party/fixture/header.h'})
            self.assertEqual(target['categorized_input_counts']['third_party/fixture'], 2)
            self.assertNotIn(str(root), json.dumps(result))
            self.assertFalse(result['distribution_authorized'])
            (stage / candidate.name).write_bytes(b'wrong')
            with self.assertRaisesRegex(ValueError, 'Built and staged target bytes differ'):
                M.capture(Path(shutil.which('ninja')), build, src, root, stage, (candidate.name,))


if __name__ == '__main__':
    unittest.main()
