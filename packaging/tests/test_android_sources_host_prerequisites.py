# SPDX-License-Identifier: Apache-2.0
"""The SDK's pinned ICU host configure requires Autoconf Archive macros."""
from pathlib import Path
import os
import re
import shlex
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class SourcesHostPrerequisites(unittest.TestCase):
    def test_real_host_packages_and_macro_are_ready_before_either_sdk_build(self):
        workflow = (ROOT / '.github/workflows/app-release-candidates.yml').read_text()
        start = workflow.index('      - name: Prepare reviewed Sources SDK for exact Android artifact\n')
        end = workflow.index('      - name: Verify unsigned package, keep only signing inputs\n', start)
        step = workflow[start:end]
        installs = re.findall(r'^\s*(sudo apt-get install .+)$', step, flags=re.M)
        self.assertEqual(len(installs), 1)
        packages = set(shlex.split(installs[0]))
        self.assertTrue({'autoconf', 'automake', 'autoconf-archive', 'libtool', 'swig',
                         'pkg-config', 'ninja-build'} <= packages)
        for check in ("dpkg-query -W -f='${Status}' autoconf-archive", 'command -v autoconf',
                      'command -v automake', 'test -s /usr/share/aclocal/ax_check_compile_flag.m4'):
            self.assertLess(step.index(installs[0]), step.index(check))
            for route in ('build-mega-android-arm64.sh', 'build-mega-android-sdk.sh'):
                self.assertLess(step.index(check), step.index(route))
        self.assertIn("github.event_name == 'push'", step)
        self.assertIn("github.ref == 'refs/heads/main'", step)
        self.assertIn('[[ "$GITHUB_REF_PROTECTED" == true ]]', step)


    @staticmethod
    def _sdk_compile_commands():
        for name in ('build-mega-android-arm64.sh', 'build-mega-android-sdk.sh'):
            source = (ROOT / 'packaging/audio-sources' / name).read_text()
            commands = [line.strip() for line in source.splitlines()
                        if 'cmake --build' in line and '--target SDKJavaBindings' in line]
            yield name, source, commands

    def test_both_pinned_sdk_build_paths_explicitly_set_java_utf8(self):
        for name, source, commands in self._sdk_compile_commands():
            with self.subTest(script=name):
                self.assertIn('TZ=UTC LC_ALL=C', source)
                self.assertEqual(len(commands), 1)
                self.assertEqual(shlex.split(commands[0])[0],
                                 'JDK_JAVAC_OPTIONS=-encoding UTF-8')
                self.assertIn('cmp -- "$wrapper"', source)

    @unittest.skipUnless(shutil.which('javac') and shutil.which('cmake') and
                         shutil.which('java'), 'Requires JDK and CMake')
    def test_utf8_reaches_pinned_sdk_post_build_java_command_under_c_locale(self):
        # The pinned SDK invokes javac directly from a CMake post-build command,
        # not via Gradle or UseJava. Exercise the same command shape with
        # synthetic Java containing the Unicode characters from the failed build.
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            probe = root / 'Probe.java'
            probe.write_text(
                'public class Probe {\n'
                '  public static void main(String[] args) {\n'
                '    String text = "€ — ±";\n'
                '    if (text.length() != 5 || text.charAt(0) != 0x20ac || '
                'text.charAt(2) != 0x2014 || text.charAt(4) != 0x00b1) '
                'throw new AssertionError("encoding");\n'
                '  }\n'
                '}\n', encoding='utf-8')
            env = dict(os.environ, LC_ALL='C', JAVA_TOOL_OPTIONS='-Dfile.encoding=US-ASCII')
            env.pop('JDK_JAVAC_OPTIONS', None)
            env.pop('_JAVA_OPTIONS', None)
            env.pop('JDK_JAVA_OPTIONS', None)
            javac = shutil.which('javac')
            negative = subprocess.run([javac, '-d', tmp, str(probe)],
                                      env=env, capture_output=True)
            self.assertNotEqual(negative.returncode, 0)
            self.assertIn(b'unmappable character', negative.stderr)
            (root / 'CMakeLists.txt').write_text(
                'cmake_minimum_required(VERSION 3.20)\n'
                'project(Utf8Probe LANGUAGES NONE)\n'
                'find_package(Java REQUIRED COMPONENTS Development)\n'
                'set(JAVA_OUTPUT_DIR "${CMAKE_CURRENT_SOURCE_DIR}")\n'
                'add_custom_target(SDKJavaBindings ALL)\n'
                'add_custom_command(TARGET SDKJavaBindings POST_BUILD\n'
                '  COMMAND ${Java_JAVAC_EXECUTABLE} -d ${JAVA_OUTPUT_DIR} '
                '-cp ${JAVA_OUTPUT_DIR} ${JAVA_OUTPUT_DIR}/*.java)\n',
                encoding='utf-8')
            build = root / 'build'
            subprocess.run(['cmake', '-S', tmp, '-B', str(build), '-G', 'Unix Makefiles'],
                           env=env, check=True, capture_output=True)
            for name, _, commands in self._sdk_compile_commands():
                with self.subTest(script=name):
                    (root / 'Probe.class').unlink(missing_ok=True)
                    result = subprocess.run(
                        ['bash', '-c', commands[0]],
                        env=dict(env, w=tmp, build=str(build)), capture_output=True)
                    self.assertEqual(result.returncode, 0, result.stderr.decode(errors='replace'))
                    self.assertTrue((root / 'Probe.class').is_file())
                    subprocess.run(['java', '-cp', tmp, 'Probe'], env=env,
                                   check=True, capture_output=True)


if __name__ == '__main__':
    unittest.main()
