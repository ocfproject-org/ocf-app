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

    def test_external_header_and_shape_scope_without_raw_paths(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            sdk, vs, staged = root / 'sdk', root / 'vs', root / 'stage'
            header = sdk / 'Include/10.0.26100.0/um/windows.h'
            compiler = vs / 'VC/Tools/MSVC/14.50.35717/include/vector.hpp'
            unknown = staged / 'include/synthetic-not-a-system-header.h'
            for file in (header, compiler, unknown):
                file.parent.mkdir(parents=True)
                file.write_bytes(b'synthetic header fixture')
            self.assertEqual(M.classify_system_header(header, sdk, vs),
                             ('windows-sdk-header', 'Include/10.0.26100.0/um/windows.h', M.digest(header)))
            self.assertEqual(M.classify_system_header(compiler, sdk, vs),
                             ('msvc-toolchain-header', 'VC/Tools/MSVC/14.50.35717/include/vector.hpp', M.digest(compiler)))
            self.assertIsNone(M.classify_system_header(unknown, sdk, vs))
            self.assertEqual(M.unknown_input_shape(str(unknown), unknown, sdk, vs, staged),
                             'staged-prefix/file/absolute/h')
            missing = root / 'secretish-name.private'
            shape = M.unknown_input_shape('secretish-name.private', missing, sdk, vs, staged)
            self.assertEqual(shape, 'outside-known-roots/missing/relative/other')
            self.assertNotIn('secretish', shape)
            self.assertNotIn(str(root), shape)

    def test_installed_zlib_ownership_requires_exact_port_and_file_list(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            registry, installed = root / 'registry', root / 'native/vcpkg_installed'
            port = registry / 'ports/zlib/vcpkg.json'
            port.parent.mkdir(parents=True)
            port.write_text(json.dumps({'name': 'zlib', 'version': '1.3.2'}))
            info = installed / 'vcpkg/info' / ('zlib_1.3.2_' + M.TRIPLET + '.list')
            info.parent.mkdir(parents=True)
            relative = M.TRIPLET + '/include/zlib.h'
            h = installed / relative
            h.parent.mkdir(parents=True)
            h.write_bytes(b'fixture')
            unknown = h.parent / 'unlisted.h'
            unknown.write_bytes(b'fixture')
            info.write_text(relative + '\n')
            self.assertEqual(M.installed_zlib_inputs(installed, registry), {h.resolve(): relative})
            self.assertNotIn(unknown.resolve(), M.installed_zlib_inputs(installed, registry))
            info.write_text(relative + '\n' + relative + '\n')
            with self.assertRaisesRegex(ValueError, 'duplicate'):
                M.installed_zlib_inputs(installed, registry)

    def test_exact_angle_dependency_ownership_includes_registry_headers(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            registry, installed = root / 'registry', root / 'native/vcpkg_installed'
            info = installed / 'vcpkg/info'
            info.mkdir(parents=True)
            expected = {'zlib': ('version', '1.3.2', 'zlib.h'),
                        'egl-registry': ('version-date', '2025-05-27', 'KHR/khrplatform.h'),
                        'opengl-registry': ('version-date', '2026-01-26', 'GL/glcorearb.h')}
            paths = {}
            for name, (key, version, leaf) in expected.items():
                p = registry / 'ports' / name / 'vcpkg.json'
                p.parent.mkdir(parents=True)
                p.write_text(json.dumps({'name': name, key: version}))
                relative = M.TRIPLET + '/include/' + leaf
                h = installed / relative
                h.parent.mkdir(parents=True, exist_ok=True)
                h.write_bytes(b'fixture')
                paths[h.resolve()] = (name, relative)
                (info / (name + '_' + version + '_' + M.TRIPLET + '.list')).write_text(relative + '\n')
            angle = registry / 'ports/angle/vcpkg.json'
            angle.parent.mkdir(parents=True)
            angle.write_text(json.dumps({'name': 'angle', 'version-string': 'chromium_7258', 'port-version': 2,
                                        'dependencies': list(expected) + [{'name': 'vcpkg-cmake', 'host': True}]}))
            self.assertEqual(M.installed_angle_dependency_inputs(installed, registry), paths)
            egl = info / ('egl-registry_2025-05-27_' + M.TRIPLET + '.list')
            egl.write_text(M.TRIPLET + '/include/zlib.h\n')
            with self.assertRaisesRegex(ValueError, 'Ambiguous'):
                M.installed_angle_dependency_inputs(installed, registry)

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
