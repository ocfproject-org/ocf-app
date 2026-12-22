#Requires -Version 7.0
param([Parameter(Mandatory)][string]$Root,[Parameter(Mandatory)][string]$ExpectedSid)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
if($identity.User.Value -cne $ExpectedSid -or $identity.Groups.Value -contains 'S-1-5-32-544' -or !(whoami /groups /fo csv /nh | Select-String 'S-1-16-8192')){throw 'Expected disposable medium-integrity standard account.'}
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes
$env:OCF_WINDOWS_SETUP_FIXTURE_ROOT=$Root
$loc=Join-Path $env:LOCALAPPDATA 'Programs\OCF'
$data=Join-Path $env:LOCALAPPDATA 'OCF Preview'
$stage=Join-Path $env:LOCALAPPDATA 'OCF Setup Staging'
$mode=Join-Path $env:LOCALAPPDATA 'ocf-fixture-mode.txt'
$exe=Join-Path $loc 'ocf_preview.exe'
$base=Join-Path $Root 'ocf-preview_0.1.0-alpha.48001_windows-x64-setup.exe'
$candidate=Join-Path $Root 'ocf-preview_0.1.0-alpha.48002_windows-x64-setup.exe'
$sentinel=Join-Path $data 'qa-synthetic.txt'
$uninstaller=Join-Path $loc 'unins000.exe'
foreach($p in @($loc,$data,$stage,$mode)){if(Test-Path -LiteralPath $p){throw "Existing fixture: $p"}}
function Await([scriptblock]$Probe,[string]$Label,[int]$Seconds=35) {
  $deadline=[DateTime]::UtcNow.AddSeconds($Seconds)
  do {$value=& $Probe; if($value){return $value}; Start-Sleep -Milliseconds 400}while([DateTime]::UtcNow -lt $deadline)
  throw "Timed out: $Label"
}
function Find([Diagnostics.Process]$P,[string]$Name) {
  $P.Refresh()
  if($P.HasExited -or $P.MainWindowHandle -eq 0){return $null}
  $window=[Windows.Automation.AutomationElement]::FromHandle($P.MainWindowHandle)
  $cond=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::NameProperty,$Name)
  return $window.FindFirst([Windows.Automation.TreeScope]::Descendants,$cond)
}
function Click([Diagnostics.Process]$P,[string]$Name) {
  $el=Await {Find $P $Name} "UI element $Name"
  $pattern=$null
  if(!$el.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$pattern)){throw "Not invokable: $Name"}
  $pattern.Invoke()
}
function NoExe {if(Test-Path -LiteralPath $stage){if(Get-ChildItem -LiteralPath $stage -Filter '*.exe' -Recurse){throw 'Unexpected staged installer.'}}}
function Assert-A {if([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).ProductVersion -cne '0.1.0-alpha.48001+48001'){throw 'Baseline changed before setup consent.'}}
$p=$null
try {
  # Baseline-only fixture preparation; candidate handoff is never silent.
  $prep=Start-Process -FilePath $base -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -Wait -PassThru
  if($prep.ExitCode -ne 0){throw 'Baseline install failed.'}
  Assert-A
  $null=New-Item -ItemType Directory -Force -Path $data
  'Synthetic practice data' | Set-Content -LiteralPath $sentinel
  $saved=(Get-FileHash -LiteralPath $sentinel).Hash
  'valid' | Set-Content -LiteralPath $mode
  $p=Start-Process -FilePath $exe -WorkingDirectory $loc -PassThru
  Click $p 'Check for Windows updates'
  $null=Await {Find $p 'Download setup'} 'actual About update dialog'
  Click $p 'Cancel'
  NoExe
  Assert-A
  'mismatch' | Set-Content -LiteralPath $mode
  Click $p 'Check for Windows updates'
  Click $p 'Download setup'
  $null=Await {Find $p 'GitHub'} 'rejected mismatch fallback'
  NoExe
  Assert-A
  Click $p 'Cancel'
  'valid' | Set-Content -LiteralPath $mode
  Click $p 'Check for Windows updates'
  Click $p 'Download setup'
  $null=Await {Find $p 'Open Windows setup'} 'verified setup prompt' 90
  $files=@(Get-ChildItem -LiteralPath $stage -Filter '*.exe' -Recurse)
  if($files.Count -ne 1 -or (Get-FileHash -LiteralPath $files[0].FullName).Hash -ne (Get-FileHash -LiteralPath $candidate).Hash){throw 'Staged payload differs.'}
  Click $p 'Cancel'
  $null=Await {!(Get-ChildItem -LiteralPath $stage -Filter '*.exe' -Recurse)} 'discard after cancellation'
  NoExe
  Assert-A
  Write-Host 'Verified actual About dialog cancellation and mismatch negative controls.'
  Click $p 'Check for Windows updates'
  Click $p 'Download setup'
  Click $p 'Open Windows setup'
  # Only the real candidate wizard, in this standard user/session, is admissible.
  $setup=Await {
    Get-Process | Where-Object {$_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -eq 'Setup - OCF Preview'} | Select-Object -First 1
  } 'native ShellExecuteEx opened real Setup; security policy remains in place' 90
  $owner=Invoke-CimMethod -InputObject (Get-CimInstance Win32_Process -Filter "ProcessId=$($setup.Id)") -MethodName GetOwnerSid
  if($owner.Sid -cne $ExpectedSid -or $setup.SessionId -ne $p.SessionId){throw 'Setup owner/session differs from installed app.'}
  $session=$setup.SessionId
  Assert-A
  Write-Host 'Native installer wizard opened from actual app consent under same account/session.'
  if(!$p.CloseMainWindow() -or !$p.WaitForExit(15000)){throw 'Baseline did not close normally.'}
  # Inno ready page. No silent flags or security-prompt bypass.
  if(Find $setup 'Next >'){Click $setup 'Next >'}
  Click $setup 'Install'
  Click $setup 'Finish'
  $null=Await {([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).ProductVersion -ceq '0.1.0-alpha.48002+48002')} 'candidate installed'
  if((Get-FileHash -LiteralPath $sentinel).Hash -ne $saved){throw 'Synthetic data changed.'}
  $new=Get-Process ocf_preview -ErrorAction SilentlyContinue | Where-Object {$_.SessionId -eq $session} | Select-Object -First 1
  if(!$new){$new=Start-Process -FilePath $exe -WorkingDirectory $loc -PassThru}
  $null=Await {$new.Refresh();$new.MainWindowHandle -ne 0} 'new ordinary main window'
  if(!$new.CloseMainWindow() -or !$new.WaitForExit(15000)){throw 'Candidate did not close normally.'}
  Write-Host 'Real same-account B installed, ordinary main opened, synthetic data hash preserved.'
} finally {
  if($p -and !$p.HasExited){$null=$p.CloseMainWindow()}
  # All state belongs to this disposable hosted account, not a user machine.
  # The host deletes the account after the test. Never force close an active installer.
}
