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
function Wait-Observed([scriptblock]$Observe){$deadline=[DateTime]::UtcNow.AddSeconds(45);do{try{$value=& $Observe;if($null -ne $value){return $value}}catch{$script:LastError=$_.Exception.GetType().Name};Start-Sleep -Milliseconds 200}while([DateTime]::UtcNow -lt $deadline);throw "Actual ordinary Sources UI observation timed out at $script:Stage."}
function Start-App{$script:Stage='owned-window';$script:Process=Start-Process -FilePath $App -PassThru;$script:Root=Wait-Observed { $script:Process.Refresh();if(!$script:Process.HasExited -and $script:Process.MainWindowHandle -ne 0){$node=[Windows.Automation.AutomationElement]::FromHandle($script:Process.MainWindowHandle);if($node.Current.ProcessId -eq $script:Process.Id -and $node.Current.Name -ceq 'OCF Preview'){$node}}}}
function Find-Unique([string]$Name,[bool]$Enabled=$false){
  $condition=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::ProcessIdProperty,$script:Process.Id)
  $nodes=$script:Root.FindAll([Windows.Automation.TreeScope]::Descendants,$condition)
  if($nodes.Count -gt 1200){throw 'Owned accessibility tree exceeded bound.'}
  $found=@();$seen=@{};$matches=0
  foreach($node in $nodes){
    if($node.Current.ProcessId -ne $script:Process.Id -or $node.Current.IsOffscreen -or -not (($node.Current.Name -split "`r?`n") -ccontains $Name)){continue}
    $id=$node.GetRuntimeId() -join ',';if($id -and $seen.ContainsKey($id)){continue};if($id){$seen[$id]=$true};$matches++
    if($Enabled){$pattern=$null;if(!$node.Current.IsEnabled -or !($node.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$pattern) -or $node.TryGetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern,[ref]$pattern))){continue}}
    $found+=,$node
  }
  $script:Observation=@{ownedNodes=$nodes.Count;matching=$matches;eligible=$found.Count}
  if($found.Count -eq 1){return $found[0]}
}
function Show-Control([string]$Name){$script:Stage="show:$Name";Wait-Observed {Find-Unique $Name}}
function Invoke-Control([string]$Name){$script:Stage="action:$Name";$node=Wait-Observed {Find-Unique $Name $true};$pattern=$null;if($node.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$pattern)){$pattern.Invoke()}elseif($node.TryGetCurrentPattern([Windows.Automation.SelectionItemPattern]::Pattern,[ref]$pattern)){$pattern.Select()}else{throw 'Actual accessible control has no supported action.'}}
function Open-Sources{Invoke-Control 'Library';Invoke-Control 'Sources';$null=Show-Control 'Add sources'}
function Close-App{if($null -ne $script:Process -and !$script:Process.HasExited){$script:Process.CloseMainWindow()|Out-Null;if(!$script:Process.WaitForExit(10000)){Stop-Process -Id $script:Process.Id}}}
$script:Process=$null;$script:Stage='not-started';$script:Observation=@{};$script:LastError=$null
try{
  Start-App;Open-Sources;Invoke-Control 'Add sources';$field=Show-Control 'Paste folder links';$value=$null
  if(!$field.TryGetCurrentPattern([Windows.Automation.ValuePattern]::Pattern,[ref]$value)){throw 'Actual link input is not editable.'}
  $script:Stage='focus:Paste folder links';$field.SetFocus();$null=Wait-Observed { $focused=[Windows.Automation.AutomationElement]::FocusedElement;if($focused.Current.ProcessId -eq $script:Process.Id -and (($focused.GetRuntimeId() -join ',') -ceq ($field.GetRuntimeId() -join ',')) -and [OcfSourcesWindow]::GetForegroundWindow() -eq $script:Process.MainWindowHandle){$focused} }
  $script:Stage='actual-clipboard-paste';$payload="$label`n$link";Set-Clipboard -Value $payload;[Windows.Forms.SendKeys]::SendWait('^a');[Windows.Forms.SendKeys]::SendWait('^v')
  $null=Wait-Observed { if(($value.Current.Value -replace "`r`n","`n") -ceq $payload){$field} }
  Invoke-Control 'Review links';$null=Show-Control 'Save selected sources';Invoke-Control 'Save selected sources';$null=Show-Control $label
  Close-App;Start-App;Open-Sources;$null=Show-Control $label
  '{"actualPackagedSourcesUi":true,"syntheticLinkReview":true,"actualClipboardPasteExact":true,"encryptedBookmarkSavedAndReopened":true,"providerNetworkTransfer":"not-tested"}'
}catch{[ordered]@{stage=$script:Stage;observation=$script:Observation;lastErrorType=$script:LastError;runnerAlive=$null -ne $script:Process -and !$script:Process.HasExited}|ConvertTo-Json -Compress|Write-Output;throw}finally{Close-App}
