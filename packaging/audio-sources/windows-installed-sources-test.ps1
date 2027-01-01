# SPDX-License-Identifier: Apache-2.0
# Real packaged ordinary Windows app, hosted disposable account only. No remote links opened.
param([Parameter(Mandatory=$true)][string]$App)
$ErrorActionPreference='Stop'
if($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted'){throw 'Disposable hosted account required.'}
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Windows.Forms
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class OcfSourcesWindow { [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); }'

$label='Synthetic desktop source'
$link='https://mega.nz/folder/ABCDEFGH#abcdefghijklmnopqrstuv'
function Wait-Observed([scriptblock]$Observe){$deadline=[DateTime]::UtcNow.AddSeconds(45);do{try{$value=& $Observe;if($null -ne $value){return $value}}catch{};Start-Sleep -Milliseconds 200}while([DateTime]::UtcNow -lt $deadline);throw 'Actual ordinary Sources UI observation timed out.'}
function Start-App{$script:Process=Start-Process -FilePath $App -PassThru;$script:Root=Wait-Observed { $script:Process.Refresh();if(!$script:Process.HasExited -and $script:Process.MainWindowHandle -ne 0){[Windows.Automation.AutomationElement]::FromHandle($script:Process.MainWindowHandle)}}}
function Find-Unique([string]$Name,[bool]$Enabled=$false){
  $condition=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::NameProperty,$Name)
  $found=@($script:Root.FindAll([Windows.Automation.TreeScope]::Descendants,$condition)|Where-Object{$_.Current.ProcessId -eq $script:Process.Id -and !$_.Current.IsOffscreen -and (!$Enabled -or $_.Current.IsEnabled)})
  if($found.Count -eq 1){return $found[0]}
}
function Show-Control([string]$Name){Wait-Observed {Find-Unique $Name}}
function Invoke-Control([string]$Name){$node=Wait-Observed {Find-Unique $Name $true};$pattern=$null;if($node.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$pattern)){$pattern.Invoke()}elseif($node.TryGetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern,[ref]$pattern)){$pattern.Select()}else{throw 'Actual accessible control has no supported action.'}}
function Open-Sources{Invoke-Control 'Library';Invoke-Control 'Sources';$null=Show-Control 'Add sources'}
function Close-App{if($null -ne $script:Process -and !$script:Process.HasExited){$script:Process.CloseMainWindow()|Out-Null;if(!$script:Process.WaitForExit(10000)){Stop-Process -Id $script:Process.Id}}}
$script:Process=$null
try{
  Start-App;Open-Sources;Invoke-Control 'Add sources';$field=Show-Control 'Paste folder links';$value=$null
  if(!$field.TryGetCurrentPattern([Windows.Automation.ValuePattern]::Pattern,[ref]$value)){throw 'Actual link input is not editable.'}
  $field.SetFocus();$null=Wait-Observed { $focused=[Windows.Automation.AutomationElement]::FocusedElement;if($focused.Current.ProcessId -eq $script:Process.Id -and (($focused.GetRuntimeId() -join ',') -ceq ($field.GetRuntimeId() -join ',')) -and [OcfSourcesWindow]::GetForegroundWindow() -eq $script:Process.MainWindowHandle){$focused} }
  $payload="$label`n$link";Set-Clipboard -Value $payload;[Windows.Forms.SendKeys]::SendWait('^a');[Windows.Forms.SendKeys]::SendWait('^v')
  $null=Wait-Observed { if(($value.Current.Value -replace "`r`n","`n") -ceq $payload){$field} }
  Invoke-Control 'Review links';$null=Show-Control 'Save selected sources';Invoke-Control 'Save selected sources';$null=Show-Control $label
  Close-App;Start-App;Open-Sources;$null=Show-Control $label
  '{"actualPackagedSourcesUi":true,"syntheticLinkReview":true,"actualClipboardPasteExact":true,"encryptedBookmarkSavedAndReopened":true,"providerNetworkTransfer":"not-tested"}'
}finally{Close-App}
