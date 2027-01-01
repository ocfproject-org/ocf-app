# SPDX-License-Identifier: Apache-2.0
"""The SDK's pinned ICU host configure requires Autoconf Archive macros."""
from pathlib import Path
import re
import shlex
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


if __name__ == '__main__':
    unittest.main()
