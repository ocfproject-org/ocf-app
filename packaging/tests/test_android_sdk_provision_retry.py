# SPDX-License-Identifier: Apache-2.0
"""Test only the bounded SDK download retry with disposable synthetic tools."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/'packaging/provision-pinned-android-sdk.sh'

class PinnedSdkRetry(unittest.TestCase):
    def scenario(self, mode, wrong_revision=False):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); sdk=root/'sdk'; sdk.mkdir(); bin_=root/'bin'; bin_.mkdir()
            files={
                'platforms/android-36/source.properties':'AndroidVersion.ApiLevel=36\n',
                'platforms/android-36/android.jar':'synthetic',
                'build-tools/36.0.0/source.properties':'Pkg.Revision=36.0.0\n',
                'build-tools/36.0.0/apksigner':'synthetic',
                'ndk/27.1.12297006/source.properties':'Pkg.Revision = '+('27.0.0' if wrong_revision else '27.1.12297006')+'\n',
                'ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/clang':'synthetic',
                'cmake/3.22.1/source.properties':'Pkg.Revision = 3.22.1\n',
                'cmake/3.22.1/bin/cmake':'synthetic',
            }
            for name,text in files.items():
                path=sdk/name; path.parent.mkdir(parents=True,exist_ok=True); path.write_text(text); path.chmod(0o700)
            (bin_/'sleep').write_text('#!/bin/sh\nexit 0\n');(bin_/'sleep').chmod(0o700)
            manager=root/'sdkmanager'; manager.write_text('''#!/usr/bin/env bash
set -euo pipefail
printf '%s\\n' "$*" >> "$COUNT"
n=$(wc -l < "$COUNT")
if [[ $MODE == fatal ]]; then echo 'Permission denied' >&2; exit 7; fi
if [[ $MODE == always || ( $MODE == once && $n == 1 ) ]]; then
  echo 'Error on ZipFile unknown archive' >&2; exit 5
fi
''');manager.chmod(0o700)
            count=root/'count'; env={**os.environ,'COUNT':str(count),'MODE':mode,'PATH':str(bin_)+':'+os.environ['PATH']}
            r=subprocess.run(['bash',str(SCRIPT),str(manager),str(sdk)],env=env,capture_output=True,text=True)
            rows=count.read_text().splitlines()
            self.assertTrue(all(row==f'--sdk_root={sdk} --install platforms;android-36 build-tools;36.0.0 ndk;27.1.12297006 cmake;3.22.1' for row in rows))
            return r.returncode,len(rows)

    def test_clean_and_known_corrupt_archive_retry(self):
        self.assertEqual(self.scenario('clean'),(0,1))
        self.assertEqual(self.scenario('once'),(0,2))

    def test_fail_closed_on_persistent_failure_or_other_error(self):
        self.assertEqual(self.scenario('always'),(5,3))
        self.assertEqual(self.scenario('fatal'),(7,1))
        self.assertNotEqual(self.scenario('clean',wrong_revision=True)[0],0)

    def test_current_reviewed_preview_alpha_excludes_only_future_fdroid(self):
        workflow=(ROOT/'.github/workflows/app-release-candidates.yml').read_text()
        route="needs.plan.outputs.guided-android-mode == 'guided-existing-preview-alpha-candidate' && needs.plan.outputs.android-abi-profile == 'armv7-arm64-x64' && '[\"aab\",\"preview-arm64\",\"preview-x64\",\"preview-armv7\"]'"
        fallback="'[\"apk\",\"aab\",\"preview-arm64\",\"preview-x64\",\"preview-armv7\"]'"
        self.assertLess(workflow.index(route),workflow.index(fallback))
        self.assertIn('packaging/fdroid/build-unsigned.sh',workflow)
        self.assertIn('fail-fast: false',workflow)

if __name__=='__main__':unittest.main()
