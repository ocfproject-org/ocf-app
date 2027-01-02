# SPDX-License-Identifier: Apache-2.0
# Actual user-input transport check in a disposable self-owned synthetic field.
# This is not a substitute for the ordinary Flutter Sources UI proof.
#Requires -Version 5.1
$ErrorActionPreference='Stop'
# The held PR qualification and the ordinary protected-main release both run
# the same real disposable keyboard witness. The latter additionally verifies
# the exact checked-out source and reviewed Sources activation before any input.
if($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or $env:RUNNER_OS -cne 'Windows'){throw 'Exact disposable hosted transport probe required.'}
if($env:GITHUB_EVENT_NAME -ceq 'pull_request' -and $env:GITHUB_HEAD_REF -ceq 'supervisor/desktop-mega-sources-20270101' -and $env:GITHUB_JOB -ceq 'qualified-native-bridge'){
  # Preserve the original held qualification route.
}elseif($env:GITHUB_EVENT_NAME -ceq 'push' -and $env:GITHUB_JOB -ceq 'windows'){
  & python (Join-Path $PSScriptRoot 'ordinary-desktop-sources.py') keyboard-preflight --source $env:SOURCE
  if($LASTEXITCODE -ne 0){throw 'Exact reviewed ordinary Windows transport scope required.'}
}else{throw 'Exact disposable hosted transport probe required.'}
Add-Type -AssemblyName Accessibility,System.Windows.Forms,System.Drawing
Add-Type -Path (Join-Path $PSScriptRoot '../test/windows-guided-owned-msaa.cs') -ReferencedAssemblies @('System.dll',[Accessibility.IAccessible].Assembly.Location)
if(![OcfOwnedMsaa]::KeyboardAbiVerified()){throw 'Native keyboard ABI mismatch.'}
$form=New-Object Windows.Forms.Form;$form.Text='Synthetic OCF input transport proof';$form.Width=480;$form.Height=200
$box=New-Object Windows.Forms.TextBox;$box.Multiline=$true;$box.Dock='Fill';$form.Controls.Add($box)
function Pump-Until([scriptblock]$Probe){$deadline=[DateTime]::UtcNow.AddSeconds(8);do{[Windows.Forms.Application]::DoEvents();if(& $Probe){return};Start-Sleep -Milliseconds 40}while([DateTime]::UtcNow -lt $deadline);throw 'Actual native input transport observation timed out.'}
$events=@();$stage='focus';$diag=@{}
function Send-Own([string]$Action){$r=[OcfOwnedMsaa]::SendOwnedShortcut($form.Handle,$PID,$Action);$script:events+=,@{action=$Action;accepted=$r.Accepted;expected=$r.Expected;nativeFocusBefore=$r.NativeFocusBefore;nativeFocusAfter=$r.NativeFocusAfter;win32Error=$r.Error};if($r.Accepted -ne $r.Expected -or $r.Expected -ne $(if($Action -ceq 'select-to-end'){6}else{4}) -or !$r.NativeFocusBefore -or !$r.NativeFocusAfter){throw 'Native shortcut delivery failed.'}}
try{
  $form.Show();$form.Activate();$null=$box.Focus()
  Pump-Until {$box.Focused -and [OcfOwnedMsaa]::NativeKeyboardFocused($form.Handle,$PID)}
  $stage='paste';$payload="synthetic desktop input`nsecond line";[Windows.Forms.Clipboard]::SetText($payload)
  Send-Own 'select-all';Send-Own 'paste';Pump-Until {($box.Text -replace "`r`n","`n") -ceq $payload}
  $stage='select-entire-multiline';Send-Own 'start-of-text';Pump-Until {$box.SelectionStart -eq 0 -and $box.SelectionLength -eq 0}
  Send-Own 'select-to-end';Pump-Until {$diag.selectionStart=$box.SelectionStart;$diag.selectedLength=$box.SelectionLength;$diag.textLength=$box.Text.Length; $box.SelectionStart -eq 0 -and $box.SelectionLength -eq $box.Text.Length}
  $stage='copy';$sentinel='synthetic-copy-'+[Guid]::NewGuid().ToString('N');[Windows.Forms.Clipboard]::SetText($sentinel)
  if([Windows.Forms.Clipboard]::GetText() -cne $sentinel){throw 'Synthetic clipboard sentinel unavailable.'}
  Send-Own 'copy';Pump-Until {$copy=[Windows.Forms.Clipboard]::GetText();$diag.copiedLength=$copy.Length;$diag.copyChanged=$copy -cne $sentinel;($copy -replace "`r`n","`n") -ceq $payload}
  [ordered]@{actualNativeKeyboardTransport=$true;syntheticActualTextCopy=$true;flutterSourcesUiVerified=$false;events=$events;selection=$diag}|ConvertTo-Json -Depth 5 -Compress
}catch{[ordered]@{actualNativeKeyboardTransport=$false;flutterSourcesUiVerified=$false;stage=$stage;events=$events;selection=$diag;errorType=$_.Exception.GetType().Name}|ConvertTo-Json -Depth 5 -Compress;throw}finally{$form.Close();$form.Dispose();$box.Dispose();[Windows.Forms.Clipboard]::Clear()}
