import pathlib
import subprocess
import sys
import tempfile
import unittest

HELPER = pathlib.Path(__file__).resolve().parents[1] / 'apple/apple-sources-proof/capture-dependency-failure.py'

class AppleSourceDependencyFailureTests(unittest.TestCase):
    def test_pinned_icu_host_prerequisites_and_macro_are_verified_before_sdk_configure(self):
        script = (HELPER.parents[2] / 'audio-sources/prepare-mega-apple-package.sh').read_text()
        self.assertIn('for package in autoconf automake autoconf-archive;', script)
        self.assertIn('brew install "${missing[@]}"', script)
        self.assertIn('brew --prefix autoconf-archive', script)
        self.assertIn('ax_check_compile_flag.m4', script)
        self.assertIn("m4_ifndef([AX_CHECK_COMPILE_FLAG]", script)
        self.assertIn('autoreconf -fi; ./configure', script)
        self.assertLess(script.index('phase=icu-host-prerequisites'), script.index('phase=bootstrap'))
        self.assertLess(script.index('autoreconf -fi; ./configure'), script.index('phase=bootstrap'))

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
