# SPDX-License-Identifier: Apache-2.0
"""Review the held Windows Sources harness's native ownership and evidence contract."""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class WindowsSourcesHarness(unittest.TestCase):
    def setUp(self):
        self.ps=(ROOT/'packaging/audio-sources/windows-installed-sources-test.ps1').read_text()
        self.msaa=(ROOT/'packaging/test/windows-guided-owned-msaa.cs').read_text()
        self.workflow=(ROOT/'.github/workflows/desktop-audio-sources-qualification.yml').read_text()
        self.preflight=(ROOT/'packaging/audio-sources/windows-native-keyboard-preflight.ps1').read_text()
    def test_uses_actual_owned_flutter_provider_not_window_only_uia(self):
        self.assertNotIn('UIAutomationClient',self.ps)
        self.assertIn('[OcfOwnedMsaa]::Observe($script:Window,$script:Process.Id)',self.ps)
        self.assertIn('GetForegroundWindow() -ne $script:Window',self.ps)
        self.assertIn('AccessibleObjectFromWindow(hwnd, 0xfffffffcU',self.msaa)
        self.assertIn('AssertOwned(root, pid)',self.msaa)
        self.assertIn('powershell.exe -NoLogo -NoProfile -NonInteractive -STA -File packaging/audio-sources/windows-installed-sources-test.ps1',self.workflow)
    def test_checks_actual_focus_and_exact_value_before_review(self):
        self.assertLess(self.ps.index('ActivateMenuPointer()'),self.ps.index("Send-FieldShortcut 'paste'"))
        self.assertLess(self.ps.index('FocusedValue()'),self.ps.index("Invoke-Control 'Review links'"))
        self.assertLess(self.ps.index('Set-Clipboard -Value $sentinel'),self.ps.index("Send-FieldShortcut 'copy'"))
        self.assertLess(self.ps.index("Send-FieldShortcut 'copy'"),self.ps.index("Invoke-Control 'Review links'"))
        self.assertIn('Get-Clipboard -Raw',self.ps)
        self.assertIn('copyChanged',self.ps)
        self.assertIn('get_accState(child)) & 0x4',self.msaa)
        self.assertIn('get_accValue(child)',self.msaa)
        self.assertIn('Close-App;Start-App;Open-Sources;$null=Show-Control $label',self.ps)
        self.assertIn('providerNetworkTransfer":"not-tested"',self.ps)
    def test_native_keyboard_delivery_checked_before_actual_sources_and_sdk(self):
        self.assertNotIn('SendKeys',self.ps)
        self.assertIn('GetGUIThreadInfo(0,ref info)',self.msaa)
        self.assertIn('info.Focus==origin',self.msaa)
        self.assertIn('Marshal.SizeOf(typeof(KeyboardPacket))==40',self.msaa)
        self.assertIn('Marshal.SizeOf(typeof(GuiThreadInfo))==72',self.msaa)
        self.assertIn('SendKeyboardInput((uint)keys.Length,keys,Marshal.SizeOf(typeof(KeyboardPacket)))',self.msaa)
        self.assertIn('Unsupported synthetic clipboard shortcut',self.msaa)
        self.assertIn("$r.Accepted -ne $r.Expected",self.ps)
        self.assertIn("SelectionLength -eq $box.Text.Length",self.preflight)
        self.assertLess(self.preflight.index("Send-Own 'select-to-end'"),self.preflight.index("Send-Own 'copy'"))
        self.assertIn('case "select-to-end":letter=0x23;shift=true',self.msaa)
        self.assertIn('keyboardDelivery=$script:Keyboard',self.ps)
        self.assertIn('flutterSourcesUiVerified=$false',self.preflight)
        self.assertIn('Pump-Until {($box.Text',self.preflight)
        self.assertLess(self.workflow.index('windows-native-keyboard-preflight.ps1'),self.workflow.index('Check out exact official SDK and vcpkg sources (Windows)'))
        self.assertIn('Actual Windows transport preflight failed before SDK compilation',self.workflow)

    def test_ordinary_preflight_keeps_real_witness_and_exact_checked_source(self):
        self.assertIn("$env:GITHUB_EVENT_NAME -ceq 'pull_request'",self.preflight)
        self.assertIn("$env:GITHUB_JOB -ceq 'qualified-native-bridge'",self.preflight)
        self.assertIn("$env:GITHUB_EVENT_NAME -ceq 'push' -and $env:GITHUB_JOB -ceq 'windows'",self.preflight)
        self.assertLess(self.preflight.index('keyboard-preflight --source $env:SOURCE'),self.preflight.index('Add-Type -AssemblyName'))
        self.assertIn("if($LASTEXITCODE -ne 0){throw 'Exact reviewed ordinary Windows transport scope required.'}",self.preflight)
        self.assertIn("Send-Own 'copy'",self.preflight)

    def test_no_duplicate_action_or_silent_workflow_failure(self):
        self.assertEqual(self.ps.count('ActivateMenuPointer()'),1)
        self.assertEqual(self.ps.count('$node.Activate()'),1)
        self.assertIn('if($LASTEXITCODE -ne 0){throw \'Actual packaged Sources UI proof failed.\'}',self.workflow)
        self.assertIn('windows:{0}',self.workflow)
        self.assertIn('github.event.pull_request.head.sha',self.workflow)
if __name__=='__main__':unittest.main()
