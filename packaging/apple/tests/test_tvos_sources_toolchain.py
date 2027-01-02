"""Exercise actual CMake chainload arguments used by vcpkg compiler detection."""
import os
import pathlib
import shutil
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[3]
TOOLCHAIN = ROOT / 'packaging/apple/tvos-sources-proof/triplets/tvos-toolchain.cmake'


@unittest.skipUnless(shutil.which('cmake'), 'CMake unavailable')
class TvSourcesToolchain(unittest.TestCase):
    def run_toolchain(self, args, expected=None, fake_sdk_paths=False):
        with tempfile.TemporaryDirectory() as tmp:
            script = pathlib.Path(tmp) / 'probe.cmake'
            script.write_text(f'include("{TOOLCHAIN}")\n'
                              'message(STATUS "OCF_TARGET=${CMAKE_SYSTEM_NAME}:${CMAKE_OSX_SYSROOT}:${CMAKE_OSX_ARCHITECTURES}:${CMAKE_OSX_DEPLOYMENT_TARGET}")\n')
            env = dict(os.environ)
            if fake_sdk_paths:
                xcrun = pathlib.Path(tmp) / "xcrun"
                xcrun.write_text('#!/bin/sh\ncase "$2" in appletvos) echo /Xcode/AppleTVOS.sdk;; appletvsimulator) echo /Xcode/AppleTVSimulator.sdk;; *) exit 1;; esac\n')
                xcrun.chmod(0o755)
                env["PATH"] = tmp + os.pathsep + env["PATH"]
            result = subprocess.run(['cmake', *[f'-D{k}={v}' for k, v in args.items()], '-P', str(script)],
                                    cwd=tmp, text=True, capture_output=True, env=env)
        if expected:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn(f'OCF_TARGET=tvOS:{expected}:arm64:17.0', result.stdout)
        else:
            self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_actual_vcpkg_compiler_detection_device_and_simulator(self):
        for sdk, triplet in [('appletvos', 'arm64-tvos-ocf'), ('appletvsimulator', 'arm64-tvos-simulator-ocf')]:
            with self.subTest(sdk=sdk):
                self.run_toolchain({'CMAKE_OSX_SYSROOT': sdk, 'VCPKG_TARGET_TRIPLET': triplet}, sdk)
                self.run_toolchain({'VCPKG_OSX_SYSROOT': sdk, 'CMAKE_OSX_SYSROOT': sdk, 'VCPKG_TARGET_TRIPLET': triplet}, sdk)
                self.run_toolchain({'OCF_TVOS_SDK_NAME': sdk}, sdk)

    def test_nested_absolute_sysroot_only_accepts_selected_sdk(self):
        self.run_toolchain({"CMAKE_OSX_SYSROOT": "/Xcode/AppleTVOS.sdk", "OCF_TVOS_SDK_NAME": "appletvos"}, "appletvos", True)
        self.run_toolchain({"CMAKE_OSX_SYSROOT": "/Xcode/AppleTVSimulator.sdk"}, "appletvsimulator", True)
        self.run_toolchain({"CMAKE_OSX_SYSROOT": "/wrong/AppleTVOS.sdk"}, fake_sdk_paths=True)
        self.run_toolchain({"CMAKE_OSX_SYSROOT": "/Xcode/AppleTVSimulator.sdk", "OCF_TVOS_SDK_NAME": "appletvos"}, fake_sdk_paths=True)

    def test_rejects_missing_wrong_conflicting_or_non_tv_inputs(self):
        for args in ({}, {'CMAKE_OSX_SYSROOT': 'macosx'}, {'CMAKE_OSX_SYSROOT': 'iphoneos'},
                     {'CMAKE_OSX_SYSROOT': 'appletvos', 'VCPKG_OSX_SYSROOT': 'appletvsimulator'},
                     {'CMAKE_OSX_SYSROOT': 'appletvsimulator', 'VCPKG_TARGET_TRIPLET': 'arm64-tvos-ocf'},
                     {'CMAKE_OSX_SYSROOT': 'appletvos', 'VCPKG_TARGET_TRIPLET': 'arm64-osx'}):
            with self.subTest(args=args):
                self.run_toolchain(args)


class TvSourcesHostPrerequisites(unittest.TestCase):
    def test_reuses_proven_apple_host_prerequisites_before_target_build(self):
        tv=(ROOT/'packaging/apple/tvos-sources-proof/build.sh').read_text()
        apple=(ROOT/'packaging/audio-sources/prepare-mega-apple-package.sh').read_text()
        for probe in ('for package in autoconf automake autoconf-archive libtool; do',
                      'export LIBTOOLIZE="$gnu_libtool/bin/glibtoolize"',
                      'export ACLOCAL_PATH="$archive_aclocal:$gnu_libtool/share/aclocal${ACLOCAL_PATH:+:$ACLOCAL_PATH}"',
                      'test -r "$gnu_libtool/share/aclocal/libtool.m4"',
                      'test -r "$gnu_libtool/share/aclocal/ltdl.m4"',
                      'test -r "$gnu_libtool/include/ltdl.h"',
                      'test -r "$gnu_libtool/lib/libltdl.dylib" || test -r "$gnu_libtool/lib/libltdl.a"',
                      'aclocal --dry-run', 'AC_CHECK_LIB([ltdl], [lt_dlinit]',
                      'CPPFLAGS="-I$gnu_libtool/include" LDFLAGS="-L$gnu_libtool/lib" ./configure;',
                      '/usr/bin/make check)'):
            self.assertIn(probe, apple); self.assertIn(probe, tv)
            self.assertLess(tv.index(probe),tv.index('stage=bootstrap'))
        self.assertIn("grep -Eq 'System package .* is missing\\.'",tv)
        self.assertIn('"$evidence"/libtool-host-*.txt',tv)
        self.assertNotIn('export CPPFLAGS=',tv)
        self.assertNotIn('export LDFLAGS=',tv)
        self.assertNotIn('export PATH="$gnu_libtool/libexec/gnubin',tv)


@unittest.skipUnless(shutil.which('cmake'), 'CMake unavailable')
class TvSourcesSubprocessIsolation(unittest.TestCase):
    def test_exact_target_source_filter_and_fail_closed_optional_features(self):
        import runpy
        patch=runpy.run_path(str(ROOT/'packaging/apple/tvos-sources-proof/patch-mega-tvos.py'))
        before,after,count=patch['PATCHES']['cmake/modules/sdklib_target.cmake'][0]
        self.assertEqual(count,1)
        self.assertIn('target_sources(SDKlib',before)
        block=after[:after.index('target_sources(SDKlib')]
        cmake=(ROOT/'packaging/apple/tvos-sources-proof/CMakeLists.txt').read_text()
        self.assertIn('ENABLE_SYNC WITH_FUSE',cmake)
        self.assertIn('ENABLE_ISOLATED_GFX',cmake)
        for system in ('tvOS','iOS','Darwin','Linux'):
            with self.subTest(system=system),tempfile.TemporaryDirectory() as tmp:
                script=pathlib.Path(tmp)/'probe.cmake'
                script.write_text('set(SDKLIB_SOURCES src/process.cpp src/megaapi_impl.cpp)\n'+block+'message(STATUS "SOURCES=${SDKLIB_SOURCES}")\n')
                result=subprocess.run(['cmake',f'-DCMAKE_SYSTEM_NAME={system}','-P',str(script)],text=True,capture_output=True)
                self.assertEqual(result.returncode,0,result.stdout+result.stderr)
                self.assertIn('SOURCES=src/megaapi_impl.cpp' if system=='tvOS' else 'SOURCES=src/process.cpp;src/megaapi_impl.cpp',result.stdout)
        for feature in ('ENABLE_ISOLATED_GFX','ENABLE_SDKLIB_EXAMPLES','ENABLE_SDKLIB_TESTS','WITH_FUSE'):
            with self.subTest(feature=feature),tempfile.TemporaryDirectory() as tmp:
                script=pathlib.Path(tmp)/'probe.cmake';script.write_text(block)
                result=subprocess.run(['cmake','-DCMAKE_SYSTEM_NAME=tvOS',f'-D{feature}=ON','-P',str(script)],text=True,capture_output=True)
                self.assertNotEqual(result.returncode,0)
                self.assertIn('Subprocess-dependent MEGA features must remain disabled',result.stderr)


@unittest.skipUnless(shutil.which('cpp'), 'C preprocessor unavailable')
class TvSourcesDiskCapacityIsolation(unittest.TestCase):
    def test_guarded_declaration_definition_and_caller_preserve_ios(self):
        import runpy
        patches=runpy.run_path(str(ROOT/'packaging/apple/tvos-sources-proof/patch-mega-tvos.py'))['PATCHES']
        selected=[]
        for path in ('src/osx/osxutils.mm','include/mega/osx/osxutils.h','src/osx/fs.cpp'):
            matches=[(old,new,count) for old,new,count in patches[path] if old.startswith('#if TARGET_OS_IPHONE\n')]
            self.assertEqual(len(matches),1)
            old,new,count=matches[0]
            self.assertEqual(count,1)
            guard=next(line for line in new.splitlines() if line.startswith('#if '))
            selected.append(guard)
            self.assertEqual(old.splitlines()[-1],new.splitlines()[-1])
        for iphone,tv,expected in ((1,1,'POSIX'),(1,0,'FOUNDATION'),(0,0,'POSIX')):
            for guard in selected:
                source=f'{guard}\nFOUNDATION\n#else\nPOSIX\n#endif\n'
                result=subprocess.run(['cpp','-P',f'-DTARGET_OS_IPHONE={iphone}',f'-DTARGET_OS_TV={tv}'],
                                      input=source,text=True,capture_output=True,check=True)
                self.assertEqual(result.stdout.strip(),expected)


class TvSourcesProbeBundle(unittest.TestCase):
    def test_device_and_simulator_receipts_use_actual_cmake_target_file(self):
        root=ROOT/'packaging/apple/tvos-sources-proof'
        cmake=(root/'CMakeLists.txt').read_text()
        build=(root/'build.sh').read_text()
        self.assertIn('add_executable(ocf_tv_source_link_probe MACOSX_BUNDLE link-probe.mm)',cmake)
        self.assertIn('$<TARGET_FILE:ocf_tv_source_link_probe>',cmake)
        self.assertIn('ocf-tv-source-probe-path.txt',cmake)
        self.assertIn('probe="$(cat "$build/ocf-tv-source-probe-path.txt")"',build)
        self.assertIn('test "$probe" = "$build/ocf_tv_source_link_probe.app/ocf_tv_source_link_probe"',build)
        self.assertIn('test -f "$probe" && test ! -L "$probe" && test -s "$probe"',build)
        self.assertNotIn('probe="$build/ocf_tv_source_link_probe";',build)
        self.assertLess(build.index('test -f "$probe"'),build.index('xcrun lipo -archs "$probe"'))
        for proof in ('vtool -show-build "$probe"','nm -gU "$probe"','otool -L "$probe"'):
            self.assertIn(proof,build)


class TvSourcesLinkCollection(unittest.TestCase):
    def test_explicit_system_dl_and_owned_static_archives_only(self):
        import sys
        collector=ROOT/'packaging/apple/tvos-sources-proof/collect-link-inputs.py'
        with tempfile.TemporaryDirectory() as tmp:
            owned=pathlib.Path(tmp)/'owned';owned.mkdir()
            build=owned/'build';build.mkdir()
            for name in ('libSDKlib.a','libocf_tv_source_transport.a'):
                (build/name).write_bytes(b'synthetic fixture only')
            command=build/'link.txt';archives=owned/'archives.txt';flags=owned/'flags.txt'
            def invoke(extra):
                command.write_text('clang++ libSDKlib.a libocf_tv_source_transport.a -framework Foundation '+extra)
                return subprocess.run([sys.executable,str(collector),str(command),str(build),str(owned),
                                       str(archives),str(flags)],text=True,capture_output=True)
            self.assertEqual(invoke('-ldl').returncode,0)
            self.assertEqual(flags.read_text().strip(),'-framework Foundation -ldl')
            self.assertEqual(len(archives.read_text().splitlines()),2)
            rejected=invoke('-lnot_a_reviewed_tvos_system_library')
            self.assertNotEqual(rejected.returncode,0)
            self.assertIn('Unexpected unowned library flag',rejected.stderr)
            foreign=pathlib.Path(tmp)/'libforeign.a';foreign.write_bytes(b'synthetic fixture only')
            rejected=invoke(str(foreign))
            self.assertNotEqual(rejected.returncode,0)
            self.assertIn('Non-owned static dependency',rejected.stderr)
        shell=(ROOT/'packaging/apple/tvos-sources-proof/build.sh').read_text()
        self.assertLess(shell.index('cp "$link_command" "$evidence/$platform-link-command.txt"'),
                        shell.index('python3 "$here/collect-link-inputs.py"'))


if __name__ == '__main__':
    unittest.main()
