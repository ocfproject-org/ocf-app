# Build an unsigned installer around the exact portable Windows x64 release.
#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Zip,
    [Parameter(Mandatory)][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ZipSha256,
    [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+(?:-[a-z]+\.\d+)?\+\d+$')][string]$PlannedVersion,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [switch]$GuidedProduction,
    [switch]$GuidedHeldCandidate
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$zipPath = (Resolve-Path -LiteralPath $Zip).Path
if ((Get-FileHash -Algorithm SHA256 -LiteralPath $zipPath).Hash -ne $ZipSha256) { throw 'Portable ZIP checksum differs from the pinned input.' }
$version, $build = $PlannedVersion.Split('+')
if ($env:OCF_DESKTOP_GUIDED_HOST_PROOF) { throw 'Setup cannot package a guided proof build.' }
if ($GuidedProduction -and $GuidedHeldCandidate) { throw 'Held candidate and production Setup modes must remain separate.' }
if ($GuidedProduction) {
    if ($env:OCF_DESKTOP_GUIDED_PRODUCTION -cne '1' -or $env:OCF_DESKTOP_LOCALE_VERSION -cne $version -or
        $env:OCF_DESKTOP_LOCALE_BUILD -cne $build) { throw 'Exact protected guided production Setup release identity required.' }
    & python (Join-Path $PSScriptRoot 'guided-desktop-production.py') artifact --channel github-windows-preview --role zip --artifact $zipPath
    if ($LASTEXITCODE -ne 0) { throw 'Input ZIP lacks exact protected guided production admission.' }
} elseif ($GuidedHeldCandidate) {
    if ($env:OCF_DESKTOP_GUIDED_PRODUCTION -or $env:OCF_DESKTOP_GUIDED_ADMISSION_RECORD -or $env:OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE -or !$env:OCF_DESKTOP_GUIDED_BUILD_REVIEW -or
        $env:OCF_DESKTOP_LOCALE_VERSION -cne $version -or $env:OCF_DESKTOP_LOCALE_BUILD -cne $build -or
        [IO.Path]::GetFileName($zipPath) -cne "ocf-held-guided_${version}_windows-x64.zip") { throw 'Exact held candidate ZIP and staged source required.' }
} elseif ($env:OCF_DESKTOP_GUIDED_PRODUCTION -or $env:OCF_DESKTOP_GUIDED_ADMISSION_RECORD -or $env:OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE -or $env:OCF_DESKTOP_GUIDED_HELD_CANDIDATE -or $env:OCF_DESKTOP_GUIDED_BUILD_REVIEW) {
    throw 'Guided production authorization requires explicit Setup option.'
}
$numeric = "$($version.Split('-')[0]).$build"
$out = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$setup = Join-Path $out "ocf-preview_${version}_windows-x64-setup.exe"
if ($GuidedHeldCandidate) { $setup = Join-Path $out "ocf-held-guided_${version}_windows-x64-setup.exe" }
if ((Test-Path -LiteralPath $setup) -or (Test-Path -LiteralPath "$setup.sha256")) { throw 'Refusing to replace an existing Setup asset or receipt.' }
$iscc = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'
if (!(Test-Path -LiteralPath $iscc)) { throw 'Inno Setup 6.3 or newer is required.' }
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (!$vs -or $LASTEXITCODE -ne 0) { throw 'Could not locate the VS x64 redistributable files.' }
$redist = Join-Path $vs 'VC\Redist\MSVC'
$crt = Get-ChildItem -LiteralPath $redist -Directory |
    Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' } |
    Sort-Object { [version]$_.Name } -Descending |
    ForEach-Object { Join-Path $_.FullName 'x64\Microsoft.VC143.CRT' } |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (!$crt) { throw 'No app-local x64 Microsoft.VC143.CRT redistributable found.' }
$stage = Join-Path ([IO.Path]::GetTempPath()) ('ocf-setup-' + [Guid]::NewGuid().ToString('N'))
try {
    Expand-Archive -LiteralPath $zipPath -DestinationPath $stage
    $exe = Join-Path $stage 'ocf_preview.exe'
    $marker = Join-Path $stage 'ocf-install-channel.json'
    $info = [Diagnostics.FileVersionInfo]::GetVersionInfo($exe)
    if ($info.ProductVersion -cne $PlannedVersion -or $info.FileVersion -cne $PlannedVersion) { throw "Portable executable version mismatch: expected $PlannedVersion; found product $($info.ProductVersion), file $($info.FileVersion)." }
    foreach ($relative in @('ocf_engine.dll','flutter_windows.dll','file_selector_windows_plugin.dll','data\app.so','data\icudtl.dat','data\flutter_assets')) {
        if (!(Test-Path -LiteralPath (Join-Path $stage $relative))) { throw "Missing bundle part $relative." }
    }
    if (Test-Path -LiteralPath $marker) { throw 'Portable ZIP must not contain an installer marker.' }
    if ($GuidedProduction) {
        & python (Join-Path $PSScriptRoot 'guided-desktop-production.py') bundle --channel github-windows-preview --bundle $stage
        if ($LASTEXITCODE -ne 0) { throw 'Setup input guided bundle gate failed.' }
    } elseif ($GuidedHeldCandidate) {
        & python (Join-Path $PSScriptRoot 'guided-desktop-production.py') candidate-bundle --channel github-windows-preview --bundle $stage
        if ($LASTEXITCODE -ne 0) { throw 'Held Setup input bundle differs.' }
    } else {
        & (Join-Path $PSScriptRoot 'assert-ordinary-windows-guided-bundle.ps1') -Bundle $stage
    }

    foreach ($dll in @('msvcp140.dll','vcruntime140.dll','vcruntime140_1.dll')) {
        $dest = Join-Path $stage $dll
        if (!(Test-Path -LiteralPath $dest)) { Copy-Item -LiteralPath (Join-Path $crt $dll) -Destination $dest }
    }
    '{"schema":1,"channel":"github-install","platform":"windows","scope":"user","app_id":"OCFProject.OCF.Windows.User"}' | Set-Content -NoNewline -Encoding utf8NoBOM -LiteralPath $marker
    $null = New-Item -ItemType Directory -Force -Path $out
    # Production candidate output stays outside the payload glob and cannot
    # acquire the official Setup filename until its exact bytes are admitted.
    $candidateOut = $out
    if ($GuidedProduction -or $GuidedHeldCandidate) {
        $candidateOut = Join-Path $out ('.ocf-guided-held-setup-' + [Guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $candidateOut
    }
    try {
        & $iscc "/DVersionText=$version" "/DVersionTuple=$numeric" "/DPayload=$stage" "/O$candidateOut" (Join-Path $PSScriptRoot 'windows\preview.iss')
        $candidateSetup = Join-Path $candidateOut "ocf-preview_${version}_windows-x64-setup.exe"
        if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $candidateSetup)) { throw 'Inno Setup compilation did not produce the expected EXE.' }
        if ($GuidedProduction) {
            & python (Join-Path $PSScriptRoot 'guided-desktop-production.py') artifact --channel github-windows-preview --role setup --artifact $candidateSetup
            if ($LASTEXITCODE -ne 0) { throw 'Exact guided production Setup not independently admitted.' }
            Move-Item -LiteralPath $candidateSetup -Destination $setup
        } elseif ($GuidedHeldCandidate) {
            Move-Item -LiteralPath $candidateSetup -Destination $setup
        }
    } finally {
        if (($GuidedProduction -or $GuidedHeldCandidate) -and (Test-Path -LiteralPath $candidateOut)) {
            # Build-owned fresh directory under explicit output. Delete only
            # the known generated candidate, never arbitrary user data.
            $candidateSetup = Join-Path $candidateOut "ocf-preview_${version}_windows-x64-setup.exe"
            if (Test-Path -LiteralPath $candidateSetup) { Remove-Item -LiteralPath $candidateSetup -Force }
            Remove-Item -LiteralPath $candidateOut
        }
    }
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $setup).Hash.ToLowerInvariant()
    "$hash  $([IO.Path]::GetFileName($setup))" | Set-Content -Encoding utf8NoBOM -LiteralPath "$setup.sha256"
} finally {
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
