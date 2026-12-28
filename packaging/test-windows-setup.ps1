#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BaselineSetup,
    [Parameter(Mandatory)][string]$CandidateSetup,
    [Parameter(Mandatory)][string]$CandidateZip,
    [Parameter(Mandatory)][string]$BaselineVersion,
    [Parameter(Mandatory)][string]$CandidateVersion,
    [string]$ExpectedStandardSid,
    [switch]$ProjectMRehearsal,
    [string]$ReplacementProjectM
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
if (($ProjectMRehearsal -and (!$ExpectedStandardSid -or !$ReplacementProjectM -or
    $CandidateVersion -cne '0.1.0-alpha.350+60001' -or $BaselineVersion -cne '0.1.0-alpha.349+349')) -or
    (!$ProjectMRehearsal -and $ReplacementProjectM)) { throw 'Use the disposable held standard-account qualification only.' }
$location = Join-Path $env:LOCALAPPDATA 'Programs\OCF'
$data = Join-Path $env:LOCALAPPDATA 'OCF Preview'
$exe = Join-Path $location 'ocf_preview.exe'
$uninstaller = Join-Path $location 'unins000.exe'
$registry = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\OCFProject.OCF.Windows.User_is1'
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'OCF Preview.lnk'
$marker = Join-Path $location 'ocf-install-channel.json'
$sentinel = Join-Path $data 'qa-synthetic.txt'
$visualCache = Join-Path $env:LOCALAPPDATA 'OCF Preview Visualizer'
$visualConsent = Join-Path $env:LOCALAPPDATA 'OCF Preview Visualizer Consent'
$extract = Join-Path ([IO.Path]::GetTempPath()) ('ocf-installed-comparison-' + [Guid]::NewGuid().ToString('N'))
$initialPaths = @($location, $data, $registry, $shortcut)
if ($ProjectMRehearsal) { $initialPaths += @($visualCache, $visualConsent) }
foreach ($path in $initialPaths) {
    if (Test-Path -LiteralPath $path) { throw "Existing fixture at $path; refusing to touch it." }
}
function Run-Setup([string]$Path, [string[]]$Flags) {
    $p = Start-Process -FilePath $Path -ArgumentList $Flags -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "Setup/uninstall failed with code $($p.ExitCode)." }
}
function Assert-App([string]$Version, [string]$ExpectedRendererHash = '') {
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
        if ($ExpectedRendererHash) {
            $p.Refresh()
            foreach ($name in @('projectM-4.dll','libEGL.dll','libGLESv2.dll','archive.dll')) {
                $modules = @($p.Modules | Where-Object ModuleName -ieq $name)
                $expectedPath = Join-Path $location $name
                if ($modules.Count -ne 1 -or $modules[0].FileName -ine $expectedPath) {
                    throw "Installed app did not load exact adjacent renderer dependency $name."
                }
            }
            if ((Get-FileHash -LiteralPath (Join-Path $location 'projectM-4.dll')).Hash -ne $ExpectedRendererHash) {
                throw 'Loaded adjacent renderer does not match expected library bytes.'
            }
            Write-Host "Installed process loaded exact adjacent renderer $ExpectedRendererHash."
        }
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
    if ($ProjectMRehearsal) {
        # The preflight required both app-owned paths to be absent before baseline.
        foreach ($path in @($visualCache,$visualConsent)) {
            $null = New-Item -ItemType Directory -Path $path
        }
        # Synthetic prior preference only, no protected media or network fetch.
        $cacheFixture = Join-Path $visualCache 'qa-synthetic-cache-sentinel.txt'
        $consentFixture = Join-Path $visualConsent 'original-motion-v1'
        [IO.File]::WriteAllText($cacheFixture,'Synthetic separate cache')
        [IO.File]::WriteAllBytes($consentFixture,[Text.Encoding]::UTF8.GetBytes("accepted-v1`n"))
        $cacheHash = (Get-FileHash -LiteralPath $cacheFixture).Hash
        $consentHash = (Get-FileHash -LiteralPath $consentFixture).Hash
    }
    Run-Setup $CandidateSetup @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
    if ($ProjectMRehearsal) {
        Assert-App $CandidateVersion (Get-FileHash -LiteralPath (Join-Path $location 'projectM-4.dll')).Hash
    } else { Assert-App $CandidateVersion }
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
    if ($ProjectMRehearsal) {
        $dll = Join-Path $location 'projectM-4.dll'
        $pristine = Join-Path $extract 'projectM-4.dll'
        $originalRenderer = (Get-FileHash -LiteralPath $pristine).Hash
        $replacementHash = (Get-FileHash -LiteralPath $ReplacementProjectM).Hash
        if ($replacementHash -eq $originalRenderer) { throw 'Replacement must be an independently modified compatible library.' }
        try {
            Copy-Item -LiteralPath $ReplacementProjectM -Destination $dll -Force
            Assert-App $CandidateVersion $replacementHash
        } finally { Copy-Item -LiteralPath $pristine -Destination $dll -Force }
        Assert-App $CandidateVersion $originalRenderer
        Write-Host 'Compatible independently modified shared renderer loaded and original restored without admin.'
    }
    Run-Setup $uninstaller @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
    foreach ($path in @($exe, $marker, $shortcut, $registry)) {
        if (Test-Path -LiteralPath $path) { throw "Uninstaller left $path." }
    }
    if ((Get-FileHash -LiteralPath $sentinel).Hash -ne $original) { throw 'Uninstall changed synthetic data.' }
    if ($ProjectMRehearsal) {
        if ((Get-FileHash -LiteralPath $cacheFixture).Hash -ne $cacheHash -or
            (Get-FileHash -LiteralPath $consentFixture).Hash -ne $consentHash) {
            throw 'Upgrade/uninstall changed separate synthetic visualizer data or consent.'
        }
        $prefixReceipt = Get-Content -Raw -LiteralPath (Join-Path $extract 'licenses/OCF-ProjectM/receipt.json') | ConvertFrom-Json
        $optional = @($prefixReceipt.files.PSObject.Properties.Name | Where-Object { $_ -cmatch '^bin/[A-Za-z0-9_.-]+[.]dll
        if (Test-Path -LiteralPath (Join-Path $visualCache '.milkdrop-active-v1')) {
            throw 'Setup or app startup silently downloaded the original pack.'
        }
        Write-Host 'Optional runtime removed, prior app/cache/consent bytes unchanged, no implicit original pack download.'
    }
    Write-Host 'Upgrade and uninstall retained the synthetic app-data SHA-256.'
} finally {
    if (Test-Path -LiteralPath $uninstaller) { Run-Setup $uninstaller @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') }
    $cleanup = @($data, $extract)
    if ($ProjectMRehearsal) { $cleanup += @($visualCache, $visualConsent) }
    foreach ($path in $cleanup) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
    }
}
 })
        if ($optional.Count -lt 4) { throw 'Expected actual optional runtime inventory.' }
        foreach ($member in $optional) {
            $name = $member.Substring(4)
            if (Test-Path -LiteralPath (Join-Path $location $name)) { throw "Uninstaller left optional dependency $name." }
        }
        if (Test-Path -LiteralPath (Join-Path $location 'licenses/OCF-ProjectM/receipt.json')) { throw 'Uninstaller left owned ProjectM notice receipt.' }
        if (Test-Path -LiteralPath (Join-Path $visualCache '.milkdrop-active-v1')) {
            throw 'Setup or app startup silently downloaded the original pack.'
        }
        Write-Host 'Optional runtime removed, prior app/cache/consent bytes unchanged, no implicit original pack download.'
    }
    Write-Host 'Upgrade and uninstall retained the synthetic app-data SHA-256.'
} finally {
    if (Test-Path -LiteralPath $uninstaller) { Run-Setup $uninstaller @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') }
    $cleanup = @($data, $extract)
    if ($ProjectMRehearsal) { $cleanup += @($visualCache, $visualConsent) }
    foreach ($path in $cleanup) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
    }
}
