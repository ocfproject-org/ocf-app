# SPDX-License-Identifier: Apache-2.0
"""Targeted source contract regression for the genuine held Windows Setup host."""
from pathlib import Path
import re
import unittest
ROOT=Path(__file__).resolve().parents[2]
WORKFLOW=(ROOT/'.github/workflows/guided-desktop-native-proof.yml').read_text()
WINDOWS=WORKFLOW.split('\n  windows-package:\n',1)[1]
SCRIPT=(ROOT/'packaging/test/windows-guided-held-package-ui.ps1').read_text()
MINIMUM=tuple(map(int,re.search(r'^MinVersion=(\d+\.\d+\.\d+)$',(ROOT/'packaging/windows/preview.iss').read_text(),re.M)[1].split('.')))
class HeldWindowsSetupHost(unittest.TestCase):
    def test_actual_unsupported_2022_host_no_longer_selected(self):
        self.assertEqual(MINIMUM,(10,0,22000))
        self.assertLess((10,0,20348),MINIMUM)
        self.assertGreaterEqual((10,0,26100),MINIMUM)
        self.assertIn('runs-on: windows-2025',WINDOWS)
        self.assertNotIn('runs-on: windows-2022',WINDOWS)
        self.assertIn('if ($os -lt $minimum',WINDOWS)
        self.assertLess(WINDOWS.index('Verify actual hosted OS meets unchanged Setup minimum'),WINDOWS.index('Build actual held ordinary Windows ZIP and Setup'))
        self.assertIn("[version]'10.0.22000'",SCRIPT)
        self.assertLess(SCRIPT.index("[version]'10.0.22000'"),SCRIPT.index('Start-Process -FilePath $setup'))
    def test_actual_setup_exact_bytes_gate_and_closed_diagnostic(self):
        self.assertEqual(SCRIPT.count('Start-Process -FilePath $setup'),1)
        self.assertIn('$proc.ExitCode -ne 0 -or !$exePresent',SCRIPT)
        self.assertIn('exitCode=[int]$proc.ExitCode',SCRIPT)
        self.assertIn('expectedExecutablePresent=[bool]$exePresent',SCRIPT)
        self.assertIn('actualInstalledBytesVerified=$false; productionAdmission=$false; distributionAuthorized=$false',SCRIPT)
        self.assertIn('verify-windows-guided-held-package.py\') installed',SCRIPT)
        self.assertIn('verify-windows-guided-held-package.py\') runtime',SCRIPT)
        self.assertIn('setup-install-result.json',WINDOWS)
        self.assertNotIn('setup-install-local.log',WINDOWS)
        self.assertIn('package-runtime-result.json',WINDOWS)
    def test_failed_runtime_retains_diagnostic_bytes_not_publishable_output(self):
        workflow=(ROOT/'.github/workflows/app-release-candidates.yml').read_text()
        build=workflow.split('      - name: Verify Windows native audio and versioned bundle',1)[1].split('      - id: sources-proof',1)[0]
        diagnostic=build.split('      - name: Retain non-publishable Windows guided candidate after runtime failure',1)[1].split('      - id: upload',1)[0]
        self.assertIn("if: failure() && steps.windows-package-build.outputs.held-built == 'true'",diagnostic)
        self.assertIn('ocf-held-windows-diagnostic-',diagnostic)
        self.assertIn('package-build-result.json',diagnostic)
        self.assertIn('build-review.json',diagnostic)
        self.assertIn('dependency-receipt',diagnostic)
        self.assertNotIn('continue-on-error',build)
        self.assertNotIn('id: upload',diagnostic)
        self.assertLess(build.index("'held-built=true'"),build.index('& packaging/test/windows-guided-held-package-ui.ps1'))
        self.assertIn("throw 'Actual ordinary guided runtime failed'",build)
        self.assertIn('ocf-windows-x64-',build.split('      - id: upload',1)[1])
if __name__=='__main__':unittest.main()
