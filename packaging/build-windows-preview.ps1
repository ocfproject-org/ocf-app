# SPDX-License-Identifier: Apache-2.0
# Build only on an authorized Windows host with the pinned Flutter SDK and
# Visual Studio Desktop development with C++. Does not sign or publish.
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$OutputDirectory = "",
    [switch]$SmokeLaunch,
    [switch]$SmokeNativeAudio
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Build the native preview on Windows.' }
if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'Use a native x64 PowerShell session for this x64 preview.' }
$root = Split-Path -Parent $PSScriptRoot
if (!$OutputDirectory) { $OutputDirectory = Join-Path $root 'build\preview-artifacts' }
$OutputDirectory = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
Push-Location $root
try {
    $null = Get-Command flutter
    # A fresh Flutter checkout may bootstrap Dart and the Flutter tool on this
    # first call. Keep that output out of the machine-readable version probe.
    & flutter --version
    if ($LASTEXITCODE -ne 0) { throw "Flutter bootstrap failed (exit $LASTEXITCODE)." }
    $versionOutput = & flutter --version --machine
    $versionExit = $LASTEXITCODE
    if ($versionExit -ne 0) {
        $versionOutput | Write-Host
        throw "Flutter machine-version probe failed (exit $versionExit)."
    }
    try {
        $versionInfo = $versionOutput | Out-String | ConvertFrom-Json -ErrorAction Stop
    } catch {
        $versionOutput | Write-Host
        throw "Flutter machine-version probe returned invalid JSON: $_"
    }
    if ($versionInfo.frameworkVersion -ne '3.50.1') {
        throw 'Use the project-pinned Flutter 3.50.1 SDK.'
    }
    $versionText = (Select-String -LiteralPath pubspec.yaml -Pattern '^version:\s*([0-9.]+(?:-[A-Za-z0-9.]+)?)\+\d+\s*$').Matches[0].Groups[1].Value
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency verification failed.' }
    & flutter build windows --release --no-pub
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows release build failed.' }
    $bundle = Join-Path $root 'build\windows\x64\runner\Release'
    foreach ($name in @('ocf_preview.exe', 'ocf_engine.dll', 'flutter_windows.dll',
            'file_selector_windows_plugin.dll', 'data\app.so', 'data\icudtl.dat', 'data\flutter_assets')) {
        if (!(Test-Path -LiteralPath (Join-Path $bundle $name))) {
            throw "Release bundle is missing $name."
        }
    }
    $null = New-Item -ItemType Directory -Force -Path $OutputDirectory
    $archive = Join-Path $OutputDirectory "ocf-preview_${versionText}_windows-x64.zip"
    if (Test-Path -LiteralPath $archive) { throw "Refusing to overwrite $archive." }
    Compress-Archive -Path (Join-Path $bundle '*') -DestinationPath $archive
    Get-FileHash -LiteralPath $archive -Algorithm SHA256
    if ($SmokeLaunch -or $SmokeNativeAudio) {
        $scratch = Join-Path ([IO.Path]::GetTempPath()) ("ocf-smoke-" + [Guid]::NewGuid().ToString('N'))
        $process = $null
        $originalLocalAppData = $env:LOCALAPPDATA
        try {
            Expand-Archive -LiteralPath $archive -DestinationPath $scratch
            if ($SmokeNativeAudio) {
                $null = Get-Command python
                & python (Join-Path $root 'tool\check-packaged-audio.py') (Join-Path $scratch 'ocf_engine.dll')
                if ($LASTEXITCODE -ne 0) { throw "Packaged Windows native audio file check failed." }
            }
            if (!$SmokeLaunch) { return }
            $testLocalAppData = Join-Path $scratch 'test-local-app-data'
            $null = New-Item -ItemType Directory -Path $testLocalAppData
            # Only the preview child inherits this isolated profile.
            try {
                $env:LOCALAPPDATA = $testLocalAppData
                $process = Start-Process -PassThru -FilePath (Join-Path $scratch 'ocf_preview.exe') -WorkingDirectory $root
            } finally {
                $env:LOCALAPPDATA = $originalLocalAppData
            }
            $limit = (Get-Date).AddSeconds(30)
            do {
                Start-Sleep -Milliseconds 500
                $process.Refresh()
            } until ($process.HasExited -or $process.MainWindowTitle -eq 'OCF Preview' -or (Get-Date) -ge $limit)
            if ($process.HasExited -or $process.MainWindowTitle -ne 'OCF Preview') {
                throw 'The extracted app did not open the expected window.'
            }
            Write-Output 'PASS: extracted Windows x64 app opened the OCF Preview window. Audio output is not tested by this smoke test.'
        } finally {
            if ($process -and !$process.HasExited) {
                $null = $process.CloseMainWindow()
                if (!$process.WaitForExit(5000)) { Stop-Process -Id $process.Id -Force }
            }
            if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Recurse -Force }
        }
    }
} finally {
    Pop-Location
}
