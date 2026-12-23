# SPDX-License-Identifier: Apache-2.0
# Build only on an authorized Windows host with the pinned Flutter SDK and
# Visual Studio Desktop development with C++. Does not sign or publish.
#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$OutputDirectory = "",
    [string]$PlannedVersion = "",
    [string]$PreviousSource = "",
    [switch]$SmokeLaunch,
    [switch]$SmokeNativeAudio,
    [switch]$StagedLocaleSource
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Build the native preview on Windows.' }
if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'Use a native x64 PowerShell session for this x64 preview.' }
$root = Split-Path -Parent $PSScriptRoot
if ($StagedLocaleSource -and !$OutputDirectory) { throw 'Staged builds require explicit output outside scratch.' }
if ($StagedLocaleSource -and (!$PlannedVersion -or $PreviousSource)) { throw 'Use exact PlannedVersion and no PreviousSource for staged builds.' }
if (!$StagedLocaleSource -and $env:OCF_DESKTOP_LOCALE_PAYLOAD -eq '1') { throw 'Locale-marked build requires -StagedLocaleSource.' }
if (!$OutputDirectory) { $OutputDirectory = Join-Path $root 'build\preview-artifacts' }
$OutputDirectory = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
$changelog = Join-Path $root 'CHANGELOG.md'
$originalChangelog = $null
Push-Location $root
try {
    $null = Get-Command flutter
    # A fresh Windows SDK can print bootstrap diagnostics before its JSON.
    $versionOutput = & flutter --no-version-check --version --machine | Out-String
    if ($LASTEXITCODE -ne 0) {
        Write-Output $versionOutput
        throw 'Unable to inspect the pinned Flutter SDK.'
    }
    $jsonStart = $versionOutput.IndexOf('{')
    if ($jsonStart -lt 0) {
        Write-Output $versionOutput
        throw 'Flutter did not return its machine-readable version.'
    }
    $versionInfo = $versionOutput.Substring($jsonStart) | ConvertFrom-Json
    if ($versionInfo.frameworkVersion -ne '3.50.1') {
        throw 'Use the project-pinned Flutter 3.50.1 SDK.'
    }
    if (!$StagedLocaleSource -and ([bool]$PlannedVersion -ne [bool]$PreviousSource)) {
        throw 'Supply both PlannedVersion (version+build) and PreviousSource (full commit SHA).'
    }
    $versionLine = $PlannedVersion
    if (!$versionLine) {
        $versionLine = (Select-String -LiteralPath pubspec.yaml -Pattern '^version:\s*(\S+)\s*$').Matches[0].Groups[1].Value
    }
    if ($versionLine -cnotmatch '^(?<name>(?:0|[1-9][0-9]{0,4})\.(?:0|[1-9][0-9]{0,4})\.(?:0|[1-9][0-9]{0,4})(?:-[a-z]+\.[1-9][0-9]*)?)\+(?<build>[1-9][0-9]{0,4})$') {
        throw 'Use a numeric Windows build and an unambiguous app version.'
    }
    $versionText = $Matches.name
    $buildNumber = $Matches.build
    $productTuple = @($versionText.Split('-')[0].Split('.') | ForEach-Object { [int]$_ }) + [int]$buildNumber
    if ($productTuple | Where-Object { $_ -gt 65535 }) {
        throw 'Windows PE version fields must fit in unsigned 16-bit integers.'
    }
    $localeDefines = @()
    if ($StagedLocaleSource) {
        $source = $env:OCF_DESKTOP_LOCALE_REVISION
        $epoch = $env:SOURCE_DATE_EPOCH
        if ($env:OCF_DESKTOP_LOCALE_PAYLOAD -cne '1' -or $source -cnotmatch '^[a-f0-9]{40}
    if ($LASTEXITCODE -ne 0 -or $source -cnotmatch '^[a-f0-9]{40}$') {
        throw 'Could not determine the build source.'
    }
    $epoch = (& git show -s --format=%ct $source)
    if ($LASTEXITCODE -ne 0 -or $epoch -notmatch '^[0-9]+$') {
        throw 'Could not determine the build source date.'
    }
    }
    $utcDate = [DateTimeOffset]::FromUnixTimeSeconds([long]$epoch).UtcDateTime.ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
    if ($PlannedVersion -and !$StagedLocaleSource) {
        if ($PreviousSource -cnotmatch '^[a-f0-9]{40}$') { throw 'Use a full previous source commit SHA.' }
        & git diff --exit-code HEAD -- CHANGELOG.md
        if ($LASTEXITCODE -ne 0) { throw 'The tracked changelog must be clean before overlaying release notes.' }
        $originalChangelog = [IO.File]::ReadAllBytes($changelog)
        & python -X utf8 packaging/render-github-prerelease-notes.py --previous $PreviousSource --source $source --version $versionText --bundled --output $changelog
        if ($LASTEXITCODE -ne 0) { throw 'Could not prepare the reviewed bundled changelog.' }
    }
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency verification failed.' }
    & flutter build windows --release --no-pub "--build-name=$versionText" "--build-number=$buildNumber" "--dart-define=OCF_APP_VERSION=$versionText" "--dart-define=OCF_APP_BUILD=$buildNumber" "--dart-define=OCF_APP_BUILD_DATE_UTC=$utcDate" @localeDefines
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows release build failed.' }
    $bundle = Join-Path $root 'build\windows\x64\runner\Release'
    foreach ($name in @('ocf_preview.exe', 'ocf_engine.dll', 'flutter_windows.dll',
            'file_selector_windows_plugin.dll', 'data\app.so', 'data\icudtl.dat', 'data\flutter_assets')) {
        if (!(Test-Path -LiteralPath (Join-Path $bundle $name))) {
            throw "Release bundle is missing $name."
        }
    }
    function Assert-PreviewVersion([string]$Path) {
        $resource = [Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
        if ($resource.ProductVersion -cne $versionLine -or $resource.FileVersion -cne $versionLine) {
            throw "PE version strings do not match $versionLine."
        }
        $found = @($resource.FileMajorPart, $resource.FileMinorPart, $resource.FileBuildPart, $resource.FilePrivatePart)
        if (($found -join '.') -ne ($productTuple -join '.')) {
            throw 'Numeric PE version does not match the requested release.'
        }
    }
    Assert-PreviewVersion (Join-Path $bundle 'ocf_preview.exe')
    if ($StagedLocaleSource) {
        & python @localeGate (Join-Path $bundle 'data/flutter_assets')
        if ($LASTEXITCODE -ne 0) { throw 'Packaged desktop locale receipt verification failed.' }
    }
    $null = New-Item -ItemType Directory -Force -Path $OutputDirectory
    $archive = Join-Path $OutputDirectory "ocf-preview_${versionText}_windows-x64.zip"
    if (Test-Path -LiteralPath $archive) { throw "Refusing to overwrite $archive." }
    Compress-Archive -Path (Join-Path $bundle '*') -DestinationPath $archive
    Get-FileHash -LiteralPath $archive -Algorithm SHA256
    if ($PlannedVersion -or $SmokeLaunch -or $SmokeNativeAudio) {
        $scratch = Join-Path ([IO.Path]::GetTempPath()) ("ocf-smoke-" + [Guid]::NewGuid().ToString('N'))
        $process = $null
        $originalLocalAppData = $env:LOCALAPPDATA
        try {
            Expand-Archive -LiteralPath $archive -DestinationPath $scratch
            Assert-PreviewVersion (Join-Path $scratch 'ocf_preview.exe')
            if ($PlannedVersion) {
                $packagedHistory = Join-Path $scratch 'data/flutter_assets/CHANGELOG.md'
                if ((Get-FileHash -LiteralPath $packagedHistory).Hash -ne (Get-FileHash -LiteralPath $changelog).Hash) {
                    throw 'Packaged release history does not match the reviewed changelog.'
                }
            }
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
    try {
        if ($null -ne $originalChangelog) {
            [IO.File]::WriteAllBytes($changelog, $originalChangelog)
        }
    } finally {
        Pop-Location
    }
}
 -or
            $epoch -notmatch '^[0-9]+
    if ($LASTEXITCODE -ne 0 -or $source -cnotmatch '^[a-f0-9]{40}$') {
        throw 'Could not determine the build source.'
    }
    $epoch = (& git show -s --format=%ct $source)
    if ($LASTEXITCODE -ne 0 -or $epoch -notmatch '^[0-9]+$') {
        throw 'Could not determine the build source date.'
    }
    $utcDate = [DateTimeOffset]::FromUnixTimeSeconds([long]$epoch).UtcDateTime.ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
    if ($PlannedVersion) {
        if ($PreviousSource -cnotmatch '^[a-f0-9]{40}$') { throw 'Use a full previous source commit SHA.' }
        & git diff --exit-code HEAD -- CHANGELOG.md
        if ($LASTEXITCODE -ne 0) { throw 'The tracked changelog must be clean before overlaying release notes.' }
        $originalChangelog = [IO.File]::ReadAllBytes($changelog)
        & python -X utf8 packaging/render-github-prerelease-notes.py --previous $PreviousSource --source $source --version $versionText --bundled --output $changelog
        if ($LASTEXITCODE -ne 0) { throw 'Could not prepare the reviewed bundled changelog.' }
    }
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency verification failed.' }
    & flutter build windows --release --no-pub "--build-name=$versionText" "--build-number=$buildNumber" "--dart-define=OCF_APP_VERSION=$versionText" "--dart-define=OCF_APP_BUILD=$buildNumber" "--dart-define=OCF_APP_BUILD_DATE_UTC=$utcDate"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows release build failed.' }
    $bundle = Join-Path $root 'build\windows\x64\runner\Release'
    foreach ($name in @('ocf_preview.exe', 'ocf_engine.dll', 'flutter_windows.dll',
            'file_selector_windows_plugin.dll', 'data\app.so', 'data\icudtl.dat', 'data\flutter_assets')) {
        if (!(Test-Path -LiteralPath (Join-Path $bundle $name))) {
            throw "Release bundle is missing $name."
        }
    }
    function Assert-PreviewVersion([string]$Path) {
        $resource = [Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
        if ($resource.ProductVersion -cne $versionLine -or $resource.FileVersion -cne $versionLine) {
            throw "PE version strings do not match $versionLine."
        }
        $found = @($resource.FileMajorPart, $resource.FileMinorPart, $resource.FileBuildPart, $resource.FilePrivatePart)
        if (($found -join '.') -ne ($productTuple -join '.')) {
            throw 'Numeric PE version does not match the requested release.'
        }
    }
    Assert-PreviewVersion (Join-Path $bundle 'ocf_preview.exe')
    $null = New-Item -ItemType Directory -Force -Path $OutputDirectory
    $archive = Join-Path $OutputDirectory "ocf-preview_${versionText}_windows-x64.zip"
    if (Test-Path -LiteralPath $archive) { throw "Refusing to overwrite $archive." }
    Compress-Archive -Path (Join-Path $bundle '*') -DestinationPath $archive
    Get-FileHash -LiteralPath $archive -Algorithm SHA256
    if ($PlannedVersion -or $SmokeLaunch -or $SmokeNativeAudio) {
        $scratch = Join-Path ([IO.Path]::GetTempPath()) ("ocf-smoke-" + [Guid]::NewGuid().ToString('N'))
        $process = $null
        $originalLocalAppData = $env:LOCALAPPDATA
        try {
            Expand-Archive -LiteralPath $archive -DestinationPath $scratch
            Assert-PreviewVersion (Join-Path $scratch 'ocf_preview.exe')
            if ($PlannedVersion) {
                $packagedHistory = Join-Path $scratch 'data/flutter_assets/CHANGELOG.md'
                if ((Get-FileHash -LiteralPath $packagedHistory).Hash -ne (Get-FileHash -LiteralPath $changelog).Hash) {
                    throw 'Packaged release history does not match the reviewed changelog.'
                }
            }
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
    try {
        if ($null -ne $originalChangelog) {
            [IO.File]::WriteAllBytes($changelog, $originalChangelog)
        }
    } finally {
        Pop-Location
    }
}
 -or $env:OCF_DESKTOP_LOCALE_VERSION -cne $versionText -or
            $env:OCF_DESKTOP_LOCALE_BUILD -cne $buildNumber -or
            $env:OCF_FROZEN_CHANGELOG_SHA256 -cnotmatch '^[a-f0-9]{64}
    if ($LASTEXITCODE -ne 0 -or $source -cnotmatch '^[a-f0-9]{40}$') {
        throw 'Could not determine the build source.'
    }
    $epoch = (& git show -s --format=%ct $source)
    if ($LASTEXITCODE -ne 0 -or $epoch -notmatch '^[0-9]+$') {
        throw 'Could not determine the build source date.'
    }
    $utcDate = [DateTimeOffset]::FromUnixTimeSeconds([long]$epoch).UtcDateTime.ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
    if ($PlannedVersion) {
        if ($PreviousSource -cnotmatch '^[a-f0-9]{40}$') { throw 'Use a full previous source commit SHA.' }
        & git diff --exit-code HEAD -- CHANGELOG.md
        if ($LASTEXITCODE -ne 0) { throw 'The tracked changelog must be clean before overlaying release notes.' }
        $originalChangelog = [IO.File]::ReadAllBytes($changelog)
        & python -X utf8 packaging/render-github-prerelease-notes.py --previous $PreviousSource --source $source --version $versionText --bundled --output $changelog
        if ($LASTEXITCODE -ne 0) { throw 'Could not prepare the reviewed bundled changelog.' }
    }
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency verification failed.' }
    & flutter build windows --release --no-pub "--build-name=$versionText" "--build-number=$buildNumber" "--dart-define=OCF_APP_VERSION=$versionText" "--dart-define=OCF_APP_BUILD=$buildNumber" "--dart-define=OCF_APP_BUILD_DATE_UTC=$utcDate"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows release build failed.' }
    $bundle = Join-Path $root 'build\windows\x64\runner\Release'
    foreach ($name in @('ocf_preview.exe', 'ocf_engine.dll', 'flutter_windows.dll',
            'file_selector_windows_plugin.dll', 'data\app.so', 'data\icudtl.dat', 'data\flutter_assets')) {
        if (!(Test-Path -LiteralPath (Join-Path $bundle $name))) {
            throw "Release bundle is missing $name."
        }
    }
    function Assert-PreviewVersion([string]$Path) {
        $resource = [Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
        if ($resource.ProductVersion -cne $versionLine -or $resource.FileVersion -cne $versionLine) {
            throw "PE version strings do not match $versionLine."
        }
        $found = @($resource.FileMajorPart, $resource.FileMinorPart, $resource.FileBuildPart, $resource.FilePrivatePart)
        if (($found -join '.') -ne ($productTuple -join '.')) {
            throw 'Numeric PE version does not match the requested release.'
        }
    }
    Assert-PreviewVersion (Join-Path $bundle 'ocf_preview.exe')
    $null = New-Item -ItemType Directory -Force -Path $OutputDirectory
    $archive = Join-Path $OutputDirectory "ocf-preview_${versionText}_windows-x64.zip"
    if (Test-Path -LiteralPath $archive) { throw "Refusing to overwrite $archive." }
    Compress-Archive -Path (Join-Path $bundle '*') -DestinationPath $archive
    Get-FileHash -LiteralPath $archive -Algorithm SHA256
    if ($PlannedVersion -or $SmokeLaunch -or $SmokeNativeAudio) {
        $scratch = Join-Path ([IO.Path]::GetTempPath()) ("ocf-smoke-" + [Guid]::NewGuid().ToString('N'))
        $process = $null
        $originalLocalAppData = $env:LOCALAPPDATA
        try {
            Expand-Archive -LiteralPath $archive -DestinationPath $scratch
            Assert-PreviewVersion (Join-Path $scratch 'ocf_preview.exe')
            if ($PlannedVersion) {
                $packagedHistory = Join-Path $scratch 'data/flutter_assets/CHANGELOG.md'
                if ((Get-FileHash -LiteralPath $packagedHistory).Hash -ne (Get-FileHash -LiteralPath $changelog).Hash) {
                    throw 'Packaged release history does not match the reviewed changelog.'
                }
            }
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
    try {
        if ($null -ne $originalChangelog) {
            [IO.File]::WriteAllBytes($changelog, $originalChangelog)
        }
    } finally {
        Pop-Location
    }
}
 -or
            (Get-FileHash -LiteralPath $changelog).Hash -ne $env:OCF_FROZEN_CHANGELOG_SHA256) {
            throw 'Invalid staged desktop release identity or frozen history.'
        }
        $localeGate = @('packaging/regular-locale-payload.py', '--channel', 'github-windows-preview',
                        '--app-revision', $source, '--version-name', $versionText, '--version-code', $buildNumber,
                        'verify-desktop-tree')
        & python @localeGate $root
        if ($LASTEXITCODE -ne 0) { throw 'Staged desktop locale receipt verification failed.' }
        $localeDefines = @('--dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true')
    } else {
    $source = (& git rev-parse HEAD)
    if ($LASTEXITCODE -ne 0 -or $source -cnotmatch '^[a-f0-9]{40}$') {
        throw 'Could not determine the build source.'
    }
    $epoch = (& git show -s --format=%ct $source)
    if ($LASTEXITCODE -ne 0 -or $epoch -notmatch '^[0-9]+$') {
        throw 'Could not determine the build source date.'
    }
    $utcDate = [DateTimeOffset]::FromUnixTimeSeconds([long]$epoch).UtcDateTime.ToString('yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
    if ($PlannedVersion) {
        if ($PreviousSource -cnotmatch '^[a-f0-9]{40}$') { throw 'Use a full previous source commit SHA.' }
        & git diff --exit-code HEAD -- CHANGELOG.md
        if ($LASTEXITCODE -ne 0) { throw 'The tracked changelog must be clean before overlaying release notes.' }
        $originalChangelog = [IO.File]::ReadAllBytes($changelog)
        & python -X utf8 packaging/render-github-prerelease-notes.py --previous $PreviousSource --source $source --version $versionText --bundled --output $changelog
        if ($LASTEXITCODE -ne 0) { throw 'Could not prepare the reviewed bundled changelog.' }
    }
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency verification failed.' }
    & flutter build windows --release --no-pub "--build-name=$versionText" "--build-number=$buildNumber" "--dart-define=OCF_APP_VERSION=$versionText" "--dart-define=OCF_APP_BUILD=$buildNumber" "--dart-define=OCF_APP_BUILD_DATE_UTC=$utcDate"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows release build failed.' }
    $bundle = Join-Path $root 'build\windows\x64\runner\Release'
    foreach ($name in @('ocf_preview.exe', 'ocf_engine.dll', 'flutter_windows.dll',
            'file_selector_windows_plugin.dll', 'data\app.so', 'data\icudtl.dat', 'data\flutter_assets')) {
        if (!(Test-Path -LiteralPath (Join-Path $bundle $name))) {
            throw "Release bundle is missing $name."
        }
    }
    function Assert-PreviewVersion([string]$Path) {
        $resource = [Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
        if ($resource.ProductVersion -cne $versionLine -or $resource.FileVersion -cne $versionLine) {
            throw "PE version strings do not match $versionLine."
        }
        $found = @($resource.FileMajorPart, $resource.FileMinorPart, $resource.FileBuildPart, $resource.FilePrivatePart)
        if (($found -join '.') -ne ($productTuple -join '.')) {
            throw 'Numeric PE version does not match the requested release.'
        }
    }
    Assert-PreviewVersion (Join-Path $bundle 'ocf_preview.exe')
    $null = New-Item -ItemType Directory -Force -Path $OutputDirectory
    $archive = Join-Path $OutputDirectory "ocf-preview_${versionText}_windows-x64.zip"
    if (Test-Path -LiteralPath $archive) { throw "Refusing to overwrite $archive." }
    Compress-Archive -Path (Join-Path $bundle '*') -DestinationPath $archive
    Get-FileHash -LiteralPath $archive -Algorithm SHA256
    if ($PlannedVersion -or $SmokeLaunch -or $SmokeNativeAudio) {
        $scratch = Join-Path ([IO.Path]::GetTempPath()) ("ocf-smoke-" + [Guid]::NewGuid().ToString('N'))
        $process = $null
        $originalLocalAppData = $env:LOCALAPPDATA
        try {
            Expand-Archive -LiteralPath $archive -DestinationPath $scratch
            Assert-PreviewVersion (Join-Path $scratch 'ocf_preview.exe')
            if ($PlannedVersion) {
                $packagedHistory = Join-Path $scratch 'data/flutter_assets/CHANGELOG.md'
                if ((Get-FileHash -LiteralPath $packagedHistory).Hash -ne (Get-FileHash -LiteralPath $changelog).Hash) {
                    throw 'Packaged release history does not match the reviewed changelog.'
                }
            }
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
    try {
        if ($null -ne $originalChangelog) {
            [IO.File]::WriteAllBytes($changelog, $originalChangelog)
        }
    } finally {
        Pop-Location
    }
}
