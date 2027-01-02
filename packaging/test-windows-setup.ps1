#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BaselineSetup,
    [Parameter(Mandatory)][string]$CandidateSetup,
    [Parameter(Mandatory)][string]$CandidateZip,
    [Parameter(Mandatory)][string]$BaselineVersion,
    [Parameter(Mandatory)][string]$CandidateVersion,
    [string]$ExpectedStandardSid,
    [switch]$GuidedRollback
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($ExpectedStandardSid) {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $adminSid = 'S-1-5-32-544'
    $integrity = whoami /groups /fo csv /nh
    if ($identity.User.Value -cne $ExpectedStandardSid -or
        $identity.Groups.Value -contains $adminSid -or
        !($integrity -match 'S-1-16-8192')) {
        throw 'A non-administrator, medium-integrity Windows token is required.'
    }
    Write-Host 'Verified standard-user token and medium integrity before Setup.'
} elseif (!$env:GITHUB_ACTIONS -or !$env:RUNNER_TEMP) {
    throw 'Run only on a disposable GitHub-hosted Windows runner.'
}
$location = Join-Path $env:LOCALAPPDATA 'Programs\OCF'
$data = Join-Path $env:LOCALAPPDATA 'OCF Preview'
$exe = Join-Path $location 'ocf_preview.exe'
$uninstaller = Join-Path $location 'unins000.exe'
$registry = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\OCFProject.OCF.Windows.User_is1'
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'OCF Preview.lnk'
$marker = Join-Path $location 'ocf-install-channel.json'
$sentinel = Join-Path $data 'qa-synthetic.txt'
$extract = Join-Path ([IO.Path]::GetTempPath()) ('ocf-installed-comparison-' + [Guid]::NewGuid().ToString('N'))
foreach ($path in @($location, $data, $registry, $shortcut)) {
    if (Test-Path -LiteralPath $path) { throw "Existing fixture at $path; refusing to touch it." }
}
function Run-Setup([string]$Path, [string[]]$Flags) {
    $p = Start-Process -FilePath $Path -ArgumentList $Flags -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "Setup/uninstall failed with code $($p.ExitCode)." }
}
function Assert-App([string]$Version) {
    if ([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).ProductVersion -cne $Version) { throw 'Installed app version mismatch.' }
    if (!(Test-Path -LiteralPath $registry) -or !(Test-Path -LiteralPath $shortcut)) { throw 'Missing per-user uninstall entry or Start Menu shortcut.' }
    $p = Start-Process -FilePath $exe -WorkingDirectory $location -PassThru
    try {
        $until = [DateTime]::UtcNow.AddSeconds(40)
        do {
            Start-Sleep -Milliseconds 500
            $p.Refresh()
            if ($p.HasExited) { throw "Installed application exited with code $($p.ExitCode)." }
        } until ($p.MainWindowHandle -ne 0 -or [DateTime]::UtcNow -ge $until)
        if ($p.MainWindowHandle -eq 0) { throw 'Installed application did not open its Windows UI.' }
        if (!$p.CloseMainWindow() -or !$p.WaitForExit(10000)) { throw 'Installed application did not close normally.' }
    } finally {
        if (!$p.HasExited) { Stop-Process -Id $p.Id -Force }
    }
    Write-Host "Installed Windows UI launched and closed: $Version"
}
try {
    Run-Setup $BaselineSetup @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
    Assert-App $BaselineVersion
    $null = New-Item -ItemType Directory -Path $data -Force
    'Synthetic OCF user data' | Set-Content -LiteralPath $sentinel -Encoding utf8NoBOM
    $original = (Get-FileHash -LiteralPath $sentinel).Hash
    Run-Setup $CandidateSetup @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
    Assert-App $CandidateVersion
    $expectedMarker = '{"schema":1,"channel":"github-install","platform":"windows","scope":"user","app_id":"OCFProject.OCF.Windows.User"}'
    if ((Get-Content -Raw -LiteralPath $marker) -cne $expectedMarker) { throw 'Installer ownership marker mismatch.' }
    if ((Get-FileHash -LiteralPath $sentinel).Hash -ne $original) { throw 'Upgrade changed synthetic data.' }
    Expand-Archive -LiteralPath $CandidateZip -DestinationPath $extract
    if (Test-Path -LiteralPath (Join-Path $extract 'ocf-install-channel.json')) { throw 'Portable ZIP is incorrectly marked.' }
    $count = 0
    foreach ($file in Get-ChildItem -LiteralPath $extract -File -Recurse) {
        $relative = [IO.Path]::GetRelativePath($extract, $file.FullName)
        $installed = Join-Path $location $relative
        if ((Get-FileHash -LiteralPath $installed).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) {
            throw "Installed ZIP payload differs: $relative."
        }
        $count++
    }
    Write-Host "All $count portable payload files byte-for-byte unchanged."
    Run-Setup $uninstaller @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
    foreach ($path in @($exe, $marker, $shortcut, $registry)) {
        if (Test-Path -LiteralPath $path) { throw "Uninstaller left $path." }
    }
    if ((Get-FileHash -LiteralPath $sentinel).Hash -ne $original) { throw 'Uninstall changed synthetic data.' }
    Write-Host 'Upgrade and uninstall retained the synthetic app-data SHA-256.'
    if($GuidedRollback){
        Run-Setup $BaselineSetup @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART'); Assert-App $BaselineVersion
        if((Get-FileHash -LiteralPath $sentinel).Hash -ne $original){throw 'Rollback changed synthetic data.'}
        Run-Setup $CandidateSetup @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART'); Assert-App $CandidateVersion
        if((Get-FileHash -LiteralPath $sentinel).Hash -ne $original){throw 'Re-upgrade changed synthetic data.'}
        foreach($file in Get-ChildItem -LiteralPath $extract -File -Recurse){
            $relative=[IO.Path]::GetRelativePath($extract,$file.FullName);if((Get-FileHash -LiteralPath (Join-Path $location $relative)).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash){throw 'Re-upgraded exact payload differs.'}
        }
        Run-Setup $uninstaller @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
        if((Get-FileHash -LiteralPath $sentinel).Hash -ne $original){throw 'Post-rollback uninstall changed synthetic data.'}
    }
} finally {
    if (Test-Path -LiteralPath $uninstaller) { Run-Setup $uninstaller @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') }
    foreach ($path in @($data, $extract)) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
    }
}
