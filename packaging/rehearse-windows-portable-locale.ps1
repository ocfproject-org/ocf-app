# SPDX-License-Identifier: Apache-2.0
# Disposable Windows QA only: no workflow publication, credentials or install.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Repository,
    [Parameter(Mandatory)][string]$TrueMain,
    [Parameter(Mandatory)][string]$Projection,
    [Parameter(Mandatory)][string]$ProjectionSha256,
    [Parameter(Mandatory)][string]$Plan,
    [Parameter(Mandatory)][string]$PlanSha256,
    [Parameter(Mandatory)][ValidateRange(1, 65535)][int]$Build,
    [switch]$BuildOnly,
    [switch]$HostedStandardUser
)
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT' -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
    throw 'Use native x64 Windows.'
}
$principal = [Security.Principal.WindowsPrincipal]::new(
    [Security.Principal.WindowsIdentity]::GetCurrent()
)
if (!$BuildOnly -and $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run in a standard non-elevated Windows user session.'
}

$scratch = Join-Path ([IO.Path]::GetTempPath()) ("ocf-win-locale-" + [Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $scratch
try {
    $source = Join-Path $scratch 'source'
    $archiveDir = Join-Path $scratch 'archive'
    $stage = Join-Path $PSScriptRoot 'stage_windows_portable_locale.py'
    $stageArgs = @(
        '--repository', $Repository, '--true-main', $TrueMain,
        '--projection', $Projection, '--projection-sha256', $ProjectionSha256,
        '--plan', $Plan, '--plan-sha256', $PlanSha256, '--output', $source, '--build', "$Build"
    )
    $report = & python -B -X utf8 $stage @stageArgs
    if ($LASTEXITCODE -ne 0) { throw 'Could not stage frozen Windows locale source.' }
    $proof = $report | ConvertFrom-Json
    if ($proof.status -cne 'staged-source-only') { throw 'Unexpected staging evidence.' }

    # This isolated copy of the ordinary Windows bundler launches only the
    # extracted ZIP; its native audio smoke uses a synthetic file.
    & (Join-Path $source 'packaging/build-windows-preview.ps1') -OutputDirectory $archiveDir -SmokeNativeAudio -SmokeLaunch:(!$BuildOnly)
    $archive = Join-Path $archiveDir "ocf-preview_$($proof.version)_windows-x64.zip"
    $sha = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
    $probe = Join-Path $PSScriptRoot 'windows_portable_locale_probe.py'
    $probeArgs = @(
        '--plan', $Plan, '--plan-sha256', $PlanSha256,
        '--registry', (Join-Path $source 'tool/private-locale-registry.json'),
        '--package', $archive, '--package-sha256', $sha
    )
    & python -B -X utf8 $probe @probeArgs
    if ($LASTEXITCODE -ne 0) { throw 'Exact archive preflight did not pass.' }
    if ($HostedStandardUser) {
        & (Join-Path $PSScriptRoot 'windows-portable-standard-host.ps1') -ExactZip $archive -ExactZipSha256 $sha
    } elseif ($BuildOnly) {
        Write-Warning 'Exact ZIP built and decoded the synthetic file; launch was not attempted in build-only mode.'
    } else {
        Write-Output 'Verified non-elevated launch and synthetic decode on this exact ZIP.'
    }
    if ($HostedStandardUser) {
        if ($env:GITHUB_HEAD_REF -ceq 'qa/windows-portable-catalog-route') {
            Write-Output 'Ambient network remains available; only bundled text surfaces were exercised. No offline, playback, download, or audio endpoint claim.'
        } else {
            Write-Output 'No deep route coverage or physical output tested.'
        }
    } else {
        Write-Output 'OS locale choice, routes, Settings persistence and physical output were not tested.'
    }
} finally {
    Remove-Item -LiteralPath $scratch -Recurse -Force
}
