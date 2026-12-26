# SPDX-License-Identifier: Apache-2.0
#Requires -Version 7.0
param([Parameter(Mandatory)][string]$Setup,[Parameter(Mandatory)][string]$Probe,[Parameter(Mandatory)][string]$ExpectedSid)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if ($identity.User.Value -cne $ExpectedSid -or $identity.Groups.Value -contains 'S-1-5-32-544' -or !(whoami /groups /fo csv /nh | Select-String 'S-1-16-8192')) { throw 'Disposable standard medium-integrity account is required.' }
$location = Join-Path $env:LOCALAPPDATA 'Programs\OCF'
$exe = Join-Path $location 'ocf_preview.exe'
$uninstaller = Join-Path $location 'unins000.exe'
$registry = 'HKCU:\Software\Classes\AppUserModelId\OCFProject.OCF.Windows.User.Reminders'
$clsid = 'HKCU:\Software\Classes\CLSID\{A592E120-3E69-4078-B87D-2BFD773FEA41}\LocalServer32'
if (Test-Path $location) { throw 'Refusing to touch existing installation.' }
function Run-Probe([string]$Action) {
    $p = Start-Process -FilePath $Probe -ArgumentList $Action -PassThru -Wait -NoNewWindow
    if ($p.ExitCode -ne 0) { throw "Native scheduler probe $Action failed ($($p.ExitCode)); runtime not admitted." }
}
function Close-Own-App {
    foreach ($p in (Get-Process -Name ocf_preview -ErrorAction SilentlyContinue | Where-Object { $_.Path -ceq $exe })) {
        if ($p.HasExited) { continue }
        if (!$p.CloseMainWindow() -or !$p.WaitForExit(10000)) { throw 'Synthetic activation process did not close normally.' }
    }
}
try {
    $p = Start-Process -FilePath $Setup -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -PassThru -Wait
    if ($p.ExitCode -ne 0) { throw 'Exact candidate Setup failed.' }
    if ((Get-ItemPropertyValue -LiteralPath $registry -Name 'CustomActivator') -cne '{A592E120-3E69-4078-B87D-2BFD773FEA41}') { throw 'Installed AUMID registration mismatch.' }
    if ((Get-ItemPropertyValue -LiteralPath $clsid -Name '(default)') -cne ('"' + $exe + '" --ocf-reminder-activated')) { throw 'Installed COM launch path mismatch.' }
    Run-Probe 'worker'
    Run-Probe 'schedule'
    # Each probe exits. The second process must see the OS-owned pending queue.
    Run-Probe 'verify'
    Run-Probe 'schedule-delivery'
    Start-Sleep -Seconds 35
    Run-Probe 'verify-delivery'
    # The installed executable itself must pass the exact identity gate and
    # cleanup-only native path before COM cold activation can be attempted.
    # This runs after the previous probe already canceled all test records.
    $identityProbe = Start-Process -FilePath $exe -ArgumentList '--ocf-reminders-uninstall' -PassThru -Wait
    Write-Host "WINDOWS_REMINDER_INSTALLED_IDENTITY_CLEANUP_EXIT $($identityProbe.ExitCode)"
    if ($identityProbe.ExitCode -ne 0) { throw 'Actual installed identity or cleanup rejected; native action is not admitted.' }
    Run-Probe 'activate'
    $until = [DateTime]::UtcNow.AddSeconds(30)
    do { Start-Sleep -Milliseconds 500; $app = Get-Process -Name ocf_preview -ErrorAction SilentlyContinue | Where-Object { $_.Path -ceq $exe } | Select-Object -First 1 } until (($app -and $app.MainWindowHandle -ne 0) -or [DateTime]::UtcNow -ge $until)
    if (!$app -or $app.MainWindowHandle -eq 0) { throw 'Native COM cold activation did not open installed UI.' }
    Close-Own-App
    # Leave an actual scheduled queue so normal Setup uninstall must remove
    # notifications before it removes the installed COM identity.
    Run-Probe 'schedule'
    $p = Start-Process -FilePath $uninstaller -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -PassThru -Wait
    if ($p.ExitCode -ne 0 -or (Test-Path $registry) -or (Test-Path $clsid) -or (Test-Path $exe)) { throw 'Setup uninstall identity cleanup failed.' }
    Write-Host 'WINDOWS_REMINDER_STANDARD_USER_PASS asynchronous FIFO worker actual native queue, OS queue persisted across process exit, delivered history, cancellation, installed COM ABI cold launch, uninstalled identity removed.'
} finally {
    if (Test-Path $exe) {
        Close-Own-App
        try { Run-Probe 'cleanup' } catch { Write-Warning 'Disposable native cleanup failed.' }
    }
    if (Test-Path $uninstaller) { Start-Process -FilePath $uninstaller -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -Wait }
}
