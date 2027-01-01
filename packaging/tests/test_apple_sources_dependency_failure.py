import pathlib
import shutil
import subprocess
import sys
import tempfile
import unittest

HELPER = pathlib.Path(__file__).resolve().parents[1] / 'apple/apple-sources-proof/capture-dependency-failure.py'

class AppleSourceDependencyFailureTests(unittest.TestCase):
    def test_pinned_icu_host_prerequisites_and_macro_are_verified_before_sdk_configure(self):
        script = (HELPER.parents[2] / 'audio-sources/prepare-mega-apple-package.sh').read_text()
        self.assertIn('for package in autoconf automake autoconf-archive libtool;', script)
        self.assertIn('brew install "${missing[@]}"', script)
        self.assertIn('brew --prefix autoconf-archive', script)
        self.assertIn('ax_check_compile_flag.m4', script)
        self.assertIn("m4_ifndef([AX_CHECK_COMPILE_FLAG]", script)
        self.assertIn('autoreconf -fi; ./configure', script)
        self.assertLess(script.index('phase=icu-host-prerequisites'), script.index('phase=bootstrap'))
        self.assertLess(script.index('autoreconf -fi; ./configure'), script.index('phase=bootstrap'))

    def test_pinned_libtool_and_ltdl_prerequisites_checked_before_sdk_bootstrap(self):
        script = (HELPER.parents[2] / 'audio-sources/prepare-mega-apple-package.sh').read_text()
        self.assertIn('brew --prefix libtool', script)
        self.assertIn('export LIBTOOLIZE="$gnu_libtool/bin/glibtoolize"', script)
        self.assertIn('export PATH="$gnu_libtool/bin:$PATH"', script)
        self.assertNotIn('export PATH="$gnu_libtool/libexec/gnubin', script)
        self.assertIn('share/aclocal/libtool.m4', script)
        self.assertIn('share/aclocal/ltdl.m4', script)
        self.assertIn('ports/vcpkg-make/configure.ac', script)
        self.assertIn('aclocal --dry-run', script)
        self.assertIn("if grep -Eq 'System package .* is missing", script)
        self.assertIn('AC_CHECK_HEADERS([ltdl.h]', script)
        self.assertIn('AC_CHECK_LIB([ltdl], [lt_dlinit]', script)
        self.assertIn('LT_INIT([disable-shared])', script)
        self.assertIn('/usr/bin/make check', script)
        self.assertIn('perl -MIPC::Cmd', script)
        self.assertIn('xcrun libtool -static', script)
        self.assertLess(script.index('phase=libtool-host-prerequisites'), script.index('phase=bootstrap'))
        self.assertLess(script.index('/usr/bin/make check'), script.index('phase=bootstrap'))

    def test_aclocal_diagnostic_rejected_even_with_success_exit(self):
        script = (HELPER.parents[2] / 'audio-sources/prepare-mega-apple-package.sh').read_text()
        marker = "if grep -Eq 'System package .* is missing"
        start = script.index(marker)
        stop = script.index('\nfi', start) + len('\nfi')
        gate = script[start:stop]
        with tempfile.TemporaryDirectory() as d:
            file = pathlib.Path(d) / 'libtool-host-aclocal.log'
            file.write_text('System package libtool is missing.\nSystem package libltdl-dev is missing.\n')
            result = subprocess.run(['bash', '-e', '-c', 'work="$1"\n' + gate + '\necho reached-bootstrap', 'gate', d], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertNotIn('reached-bootstrap', result.stdout)
            file.write_text('warning: benign notice\n')
            result = subprocess.run(['bash', '-e', '-c', 'work="$1"\n' + gate + '\necho reached-bootstrap', 'gate', d], capture_output=True, text=True, check=True)
            self.assertIn('reached-bootstrap', result.stdout)

    def test_exact_cmake_target_layout_resolved_without_skipping_native_checks(self):
        script = (HELPER.parents[2] / 'audio-sources/prepare-mega-apple-package.sh').read_text()
        cmake = (HELPER.parent / 'CMakeLists.txt').read_text()
        self.assertIn('MACOSX_BUNDLE TRUE', cmake)
        self.assertIn('MACOSX_BUNDLE FALSE', cmake)
        self.assertIn('$<TARGET_FILE:ocf_apple_source_link_probe>', cmake)
        self.assertIn('resolve-link-probe.py', script)
        self.assertIn('xcrun lipo -archs "$probe"', script)
        self.assertIn('xcrun vtool -show-build "$probe"', script)
        self.assertIn('xcrun nm -gU "$probe"', script)
        self.assertIn('xcrun otool -L "$probe"', script)
        self.assertIn('collect-link-inputs.py', script)
        self.assertIn('xcrun libtool -static', script)
        with tempfile.TemporaryDirectory() as d:
            build = pathlib.Path(d).resolve()
            name = 'ocf_apple_source_link_probe'
            bundle = build / (name + '.app')
            bundle.mkdir()
            executable = bundle / name
            executable.write_bytes(b'synthetic fixture only')
            executable.chmod(0o755)
            manifest = build / 'ocf-link-probe-path.txt'
            manifest.write_text(str(executable) + '\n')
            cmd = [sys.executable, '-I', str(HELPER.parent / 'resolve-link-probe.py'), str(build)]
            for platform in ('iphoneos', 'iphonesimulator'):
                good = subprocess.run(cmd + [platform], capture_output=True, text=True, check=True)
                self.assertEqual(good.stdout.strip(), str(executable))
            self.assertNotEqual(subprocess.run(cmd + ['macosx'], capture_output=True).returncode, 0)
            plain = build / name
            plain.write_bytes(b'wrong layout fixture')
            plain.chmod(0o755)
            manifest.write_text(str(plain) + '\n')
            self.assertNotEqual(subprocess.run(cmd + ['iphonesimulator'], capture_output=True).returncode, 0)
            good = subprocess.run(cmd + ['macosx'], capture_output=True, text=True, check=True)
            self.assertEqual(good.stdout.strip(), str(plain))
            manifest.write_text(str(executable) + '\n')
            executable.chmod(0o644)
            self.assertNotEqual(subprocess.run(cmd + ['iphoneos'], capture_output=True).returncode, 0)
            executable.chmod(0o755)
            executable.unlink()
            executable.symlink_to(plain)
            self.assertNotEqual(subprocess.run(cmd + ['iphoneos'], capture_output=True).returncode, 0)
            executable.unlink()
            executable.touch()
            executable.chmod(0o755)
            self.assertNotEqual(subprocess.run(cmd + ['iphoneos'], capture_output=True).returncode, 0)
            manifest.write_text(str(plain) + '\n' + str(executable) + '\n')
            self.assertNotEqual(subprocess.run(cmd + ['macosx'], capture_output=True).returncode, 0)
            manifest.write_text('/usr/bin/true\n')
            self.assertNotEqual(subprocess.run(cmd + ['macosx'], capture_output=True).returncode, 0)
            manifest.unlink()
            self.assertNotEqual(subprocess.run(cmd + ['macosx'], capture_output=True).returncode, 0)

    @unittest.skipUnless(shutil.which('cmake') and shutil.which('cc'), 'CMake and C compiler needed')
    def test_real_cmake_generated_native_target_path(self):
        # This portable fixture executes the exact generator expression on a
        # host compiler. Only Apple CI proves the actual Mach-O platform.
        with tempfile.TemporaryDirectory() as d:
            root = pathlib.Path(d).resolve()
            source = root / 'source'
            source.mkdir()
            cmake = (HELPER.parent / 'CMakeLists.txt').read_text()
            start = cmake.index('file(GENERATE OUTPUT')
            stop = cmake.index('target_compile_options', start)
            generation = cmake[start:stop]
            (source / 'CMakeLists.txt').write_text(
                'cmake_minimum_required(VERSION 3.24)\nproject(probe_fixture C)\n'
                'add_executable(ocf_apple_source_link_probe probe.c)\n' + generation)
            (source / 'probe.c').write_text('int main(void) { return 0; }\n')
            build = root / 'build'
            subprocess.run(['cmake', '-S', str(source), '-B', str(build)], check=True, capture_output=True)
            subprocess.run(['cmake', '--build', str(build)], check=True, capture_output=True)
            result = subprocess.run([sys.executable, '-I', str(HELPER.parent / 'resolve-link-probe.py'),
                                     str(build), 'macosx'], check=True, capture_output=True, text=True)
            subprocess.run([result.stdout.strip()], check=True, capture_output=True)
            self.assertTrue(pathlib.Path(result.stdout.strip()).is_file())

    def test_primary_error_survives_large_manifest_and_patch_logs(self):
        with tempfile.TemporaryDirectory() as d:
            work = pathlib.Path(d) / 'work'
            output = pathlib.Path(d) / 'out'
            manifest = work / 'build-ios/vcpkg-manifest-install.log'
            manifest.parent.mkdir(parents=True)
            manifest.write_text('start\n' + 'manifest line\n' * 300 + 'CMake Error: ICU requires autoconf\n' + 'manifest line\n' * 500)
            icu = work / 'vcpkg/buildtrees/icu'
            icu.mkdir(parents=True)
            for i in range(20):
                (icu / f'patch-{i}-err.log').write_text('Applied cleanly\n')
            (icu / 'autoconf-arm64-osx-err.log').write_text('actual fatal: missing aclocal macro\n' + str(work))
            result = subprocess.run([sys.executable, '-I', str(HELPER), str(work), str(output), 'ios-configure'], capture_output=True, text=True, check=True)
            files = list(output.glob('*.log'))
            evidence = '\n'.join(p.read_text() for p in files)
            self.assertIn('ICU requires autoconf', evidence)
            self.assertIn('actual fatal: missing aclocal macro', evidence)
            self.assertNotIn(str(work), evidence)
            self.assertIn('<owned-sdk-stage>', evidence)
            self.assertEqual((output/'terminal.txt').read_text(), 'ios-configure failed\n')
            self.assertLess(sum(p.stat().st_size for p in files), 2 * 1024 * 1024)
