# SPDX-License-Identifier: Apache-2.0
# Real packaged ordinary Windows app, hosted disposable account only. No remote links opened.
#Requires -Version 5.1
param([Parameter(Mandatory=$true)][string]$App)
$ErrorActionPreference='Stop'
if($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted'){throw 'Disposable hosted account required.'}
Add-Type -AssemblyName Accessibility,System.Windows.Forms
Add-Type -Path (Join-Path $PSScriptRoot '../test/windows-guided-owned-msaa.cs') -ReferencedAssemblies @('System.dll',[Accessibility.IAccessible].Assembly.Location)
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class OcfSourcesWindow {
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
 [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd,int cmd);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd,out uint pid);
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hwnd,System.Text.StringBuilder s,int max);
 public static bool Owns(IntPtr hwnd,int pid){uint p;return GetWindowThreadProcessId(hwnd,out p)!=0 && p==(uint)pid;}
}
'@
if ([OcfSourcesWindow]::SetThreadDpiAwarenessContext([IntPtr](-4)) -eq [IntPtr]::Zero) {throw 'DPI-safe observation unavailable'}
$label='Synthetic desktop source'
$link='https://mega.nz/folder/ABCDEFGH#abcdefghijklmnopqrstuv'
function Wait-Observed([scriptblock]$Observe){$deadline=[DateTime]::UtcNow.AddSeconds(45);do{try{$value=& $Observe;if($null -ne $value){return $value}}catch{$script:LastError=$_.Exception.GetType().Name};Start-Sleep -Milliseconds 200}while([DateTime]::UtcNow -lt $deadline);throw "Actual ordinary Sources UI observation timed out at $script:Stage."}
function Assert-Owner{if(!$script:Process -or $script:Process.HasExited -or ![OcfSourcesWindow]::Owns($script:Window,$script:Process.Id) -or [OcfSourcesWindow]::GetForegroundWindow() -ne $script:Window){throw 'Owned foreground window lost.'}}
function Start-App{
  $script:Stage='owned-window';$script:Process=Start-Process -FilePath $App -WorkingDirectory (Split-Path -Parent $App) -PassThru
  $script:Window=Wait-Observed {$script:Process.Refresh();if(!$script:Process.HasExited -and $script:Process.MainWindowHandle -ne 0 -and [OcfSourcesWindow]::Owns($script:Process.MainWindowHandle,$script:Process.Id)){$script:Process.MainWindowHandle}}
  [OcfSourcesWindow]::ShowWindow($script:Window,3)|Out-Null;[OcfSourcesWindow]::SetForegroundWindow($script:Window)|Out-Null
  $null=Wait-Observed {if([OcfSourcesWindow]::GetForegroundWindow() -eq $script:Window){$script:Window}}
  Assert-Owner;$title=New-Object System.Text.StringBuilder 256;[OcfSourcesWindow]::GetWindowText($script:Window,$title,256)|Out-Null
  if($title.ToString() -cne 'OCF Preview'){throw 'Unexpected owned app title.'}
}
function Find-Unique([string]$Name,[bool]$Enabled=$false){
  Assert-Owner;$snapshot=[OcfOwnedMsaa]::Observe($script:Window,$script:Process.Id);$nodes=@($snapshot.Nodes);Assert-Owner
  $matches=@($nodes|Where-Object{!$_.IsOffscreen -and [OcfOwnedMsaa]::MatchesCaption($_.Name,$Name)})
  $found=@($matches|Where-Object{!$Enabled -or $_.IsEnabled})
  $script:Observation=@{accessibilityApi='MSAA';ownedWindows=$snapshot.OwnedWindows;ownedNodes=$nodes.Count;matching=$matches.Count;eligible=$found.Count;readHresult=$snapshot.ReadHresult;directChildRead=$snapshot.DirectChildRead}
  if($found.Count -eq 1){return $found[0]}
  if($found.Count -gt 1){throw 'Ambiguous exact visible control.'}
}
function Find-Stable([string]$Name){$first=Find-Unique $Name $true;if(!$first){return};Start-Sleep -Milliseconds 450;$fresh=Find-Unique $Name $true;if(!$fresh){return};if($first.Name -ceq $fresh.Name -and $first.Left -eq $fresh.Left -and $first.Top -eq $fresh.Top -and $first.Width -eq $fresh.Width -and $first.Height -eq $fresh.Height){return $fresh}}
function Show-Control([string]$Name){$script:Stage="show:$Name";Wait-Observed {Find-Unique $Name}}
function Invoke-Control([string]$Name){$script:Stage="action:$Name";$node=Wait-Observed {Find-Stable $Name};Assert-Owner;if(!$node.Activate()){throw 'Exact accessible control has no supported action.'};Assert-Owner}
function Open-Sources{Invoke-Control 'Library';Invoke-Control 'Sources';$null=Show-Control 'Add sources'}
function Close-App{if($null -ne $script:Process -and !$script:Process.HasExited){$script:Process.CloseMainWindow()|Out-Null;if(!$script:Process.WaitForExit(10000)){Stop-Process -Id $script:Process.Id;throw 'Actual ordinary runner did not close cleanly.'}}}
function Send-FieldShortcut([string]$Action){
  $n=Find-Unique 'Paste folder links' $true;if(!$n -or !$n.IsFocused()){throw 'Exact field semantic focus lost.'}
  $row=[ordered]@{action=$Action;nativeFocus=$n.NativeFlutterKeyboardFocused();nativeFocusAfter=$false;expected=$(if($Action -ceq 'select-to-end'){6}else{4});accepted=0;win32Error=0};$script:Keyboard+=,$row
  if(!$row.nativeFocus){throw 'Actual Flutter HWND keyboard focus absent.'}
  $r=$n.SendFocusedShortcut($Action);$row.nativeFocus=$r.NativeFocusBefore;$row.nativeFocusAfter=$r.NativeFocusAfter;$row.expected=$r.Expected;$row.accepted=$r.Accepted;$row.win32Error=$r.Error
  if($r.Expected -ne $(if($Action -ceq 'select-to-end'){6}else{4}) -or $r.Accepted -ne $r.Expected -or !$r.NativeFocusBefore -or !$r.NativeFocusAfter){throw 'Native clipboard shortcut not completely delivered.'}
}
$script:Process=$null;$script:Window=[IntPtr]::Zero;$script:Stage='not-started';$script:Observation=@{};$script:Keyboard=@();$script:LastError=$null
try{
  Start-App;Open-Sources;Invoke-Control 'Add sources';$script:Stage='focus:Paste folder links';$field=Wait-Observed {Find-Stable 'Paste folder links'}
  # Precisely owned, fresh native input bounds; focus only once, then verify
  # actual field focus before emitting normal clipboard keyboard input.
  if(!$field.ActivateMenuPointer()){throw 'Exact visible input focus unavailable.'};Assert-Owner
  $null=Wait-Observed {$f=Find-Unique 'Paste folder links' $true;if($f -and $f.IsFocused()){$f}}
  $script:Stage='actual-clipboard-paste';$payload="$label`n$link";Set-Clipboard -Value $payload;Assert-Owner;Send-FieldShortcut 'select-all';Send-FieldShortcut 'paste'
  # Pinned Flutter MSAA exposes the focused field but accValue can omit its
  # text. Use a normal actual user copy, not claimed success from paste alone.
  # The fresh sentinel rules out stale clipboard contents from the earlier paste.
  $script:Stage='actual-focused-copy-readback';$f=Wait-Observed {$n=Find-Stable 'Paste folder links';if($n -and $n.IsFocused()){$n}}
  try{$value=$f.FocusedValue();$script:Observation['msaaValueLength']=$value.Length;$script:Observation['msaaValueExact']=(($value -replace "`r`n","`n") -ceq $payload)}catch{$script:Observation['msaaValueUnavailable']=$true}
  $sentinel='synthetic-copy-sentinel-' + [Guid]::NewGuid().ToString('N');Set-Clipboard -Value $sentinel
  if((Get-Clipboard -Raw) -cne $sentinel){throw 'Fresh synthetic clipboard sentinel not observed.'}
  Assert-Owner;Send-FieldShortcut 'start-of-text';Send-FieldShortcut 'select-to-end';Send-FieldShortcut 'copy'
  $null=Wait-Observed {$f=Find-Unique 'Paste folder links' $true;if($f -and $f.IsFocused()){Assert-Owner;$copy=Get-Clipboard -Raw;$script:Observation['copiedLength']=$copy.Length;$script:Observation['copyChanged']=($copy -cne $sentinel);if(($copy -replace "`r`n","`n") -ceq $payload){$f}}}
  # Review activates the real control; selection does not edit text.
  Assert-Owner
  Invoke-Control 'Review links';$null=Show-Control 'Save selected sources';Invoke-Control 'Save selected sources';$null=Show-Control $label
  Close-App;Start-App;Open-Sources;$null=Show-Control $label
  '{"actualPackagedSourcesUi":true,"accessibilityApi":"MSAA","nativeKeyboardShortcutsAccepted":true,"syntheticLinkReview":true,"actualClipboardPasteExact":true,"encryptedBookmarkSavedAndReopened":true,"providerNetworkTransfer":"not-tested"}'
}catch{[ordered]@{stage=$script:Stage;observation=$script:Observation;keyboardDelivery=$script:Keyboard;lastErrorType=$script:LastError;runnerAlive=$null -ne $script:Process -and !$script:Process.HasExited}|ConvertTo-Json -Compress|Write-Output;throw}finally{Close-App}
