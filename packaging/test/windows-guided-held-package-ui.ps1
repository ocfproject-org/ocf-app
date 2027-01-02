# SPDX-License-Identifier: Apache-2.0
#Requires -Version 7.0
$ErrorActionPreference='Stop'
$ordinary=$false
if ($env:OCF_ORDINARY_GUIDED_REVIEW -ceq '1') {
    & python (Join-Path $PSScriptRoot '../guided-desktop-ordinary-review.py') scope --source $env:REVIEWED_SOURCE --platform windows
    if ($LASTEXITCODE -ne 0) { throw 'Exact ordinary guided package scope required' }
    $ordinary=$true
}
if (!$ordinary) { if ($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or $env:GITHUB_EVENT_NAME -cne 'pull_request' -or $env:GITHUB_JOB -cne 'windows-package' -or $env:GITHUB_RUN_ATTEMPT -cne '1' -or $env:OCF_DESKTOP_GUIDED_HOST_PROOF) { throw 'Exact hosted held Setup scope required' } }

$out=Join-Path $env:RUNNER_TEMP ocf-held-guided-package-windows
$build=Get-Content -LiteralPath (Join-Path $out package-build-result.json) -Raw|ConvertFrom-Json
if ($build.source -cne $env:REVIEWED_SOURCE -or $build.distributionAuthorized -ne $false -or $build.packageBuilt -ne $true) { throw 'Held package build identity mismatch' }
$zip=Join-Path $out "ocf-held-guided_$($build.version)_windows-x64.zip"
$setup=Join-Path $out "ocf-held-guided_$($build.version)_windows-x64-setup.exe"
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant() -cne $build.artifacts.zip.sha256 -or (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash.ToLowerInvariant() -cne $build.artifacts.setup.sha256) { throw 'Held package bytes changed' }
$location=Join-Path $env:LOCALAPPDATA 'Programs\OCF'
if (Test-Path -LiteralPath $location) { throw 'Expected fresh runner without OCF installation' }
$work=Join-Path $env:RUNNER_TEMP ocf-held-guided-installed-ui
$vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs=& $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (!$vs -or $LASTEXITCODE -ne 0) { throw 'Cannot locate exact app-local CRT input' }
$crt=Get-ChildItem -LiteralPath (Join-Path $vs 'VC\Redist\MSVC') -Directory | Where-Object {$_.Name -match '^\d+\.\d+\.\d+$'} | Sort-Object { [version]$_.Name } -Descending | ForEach-Object {Join-Path $_.FullName 'x64\Microsoft.VC143.CRT'} | Where-Object {Test-Path -LiteralPath $_} | Select-Object -First 1
if (!$crt) {throw 'Exact CRT input missing'}
try {
    # Retain the real installer exit/path observation without uploading its
    # raw log or any installer bytes. Never retry or weaken the install gate.
    $os=[Environment]::OSVersion.Version
    if ($os -lt [version]'10.0.22000' -or [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture -ne 'X64') { throw 'Hosted Windows OS does not meet actual Setup minimum' }
    $installLog=Join-Path $out 'setup-install-local.log'
    $installObservation=Join-Path $out 'setup-install-result.json'
    if ((Test-Path -LiteralPath $installLog) -or (Test-Path -LiteralPath $installObservation)) { throw 'Expected fresh Setup observation' }
    $proc=Start-Process -FilePath $setup -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',('/LOG="'+$installLog+'"')) -PassThru -Wait
    $exePresent=Test-Path -LiteralPath (Join-Path $location 'ocf_preview.exe') -PathType Leaf
    $observation=[ordered]@{
        schema=1; kind='held-windows-actual-setup-install-observation'; source=$build.source
        setup_sha256=$build.artifacts.setup.sha256; osBuild=[int]$os.Build
        exitCode=[int]$proc.ExitCode; expectedExecutablePresent=[bool]$exePresent
        localSetupLogPresent=[bool](Test-Path -LiteralPath $installLog -PathType Leaf)
        installStepPassed=($proc.ExitCode -eq 0 -and $exePresent)
        actualInstalledBytesVerified=$false; productionAdmission=$false; distributionAuthorized=$false
    }
    $observation | ConvertTo-Json -Compress | Set-Content -LiteralPath $installObservation -Encoding utf8NoBOM
    if ($proc.ExitCode -ne 0 -or !$exePresent) { throw "Actual held Setup install failed (exit $($proc.ExitCode); expected executable present: $exePresent)" }
    python (Join-Path $PSScriptRoot 'verify-windows-guided-held-package.py') installed $out $location $crt
    if ($LASTEXITCODE -ne 0) { throw 'Actual installed Setup bytes differ' }
    & powershell.exe -NoLogo -NoProfile -File (Join-Path $PSScriptRoot 'windows-guided-ordinary-ui.ps1') -Bundle $location -Work $work -Source $env:REVIEWED_SOURCE -HeldPackage
    $exit=$LASTEXITCODE
    python (Join-Path $PSScriptRoot 'verify-windows-guided-held-package.py') runtime $out $work $exit
    if ($LASTEXITCODE -eq 3 -and $ordinary) { exit 3 }
    if ($LASTEXITCODE -ne 0) { throw 'Actual installed guided representative UI not verified' }
} finally {
    $uninstaller=Join-Path $location 'unins000.exe'
    if (Test-Path -LiteralPath $uninstaller) {
        $uninstall=Start-Process -FilePath $uninstaller -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -PassThru -Wait
        if ($uninstall.ExitCode -ne 0) { throw 'Held Setup cleanup failed' }
    }
}
