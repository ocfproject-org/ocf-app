# SPDX-License-Identifier: Apache-2.0
# Hosted runner only. Builds local CI outputs; never releases, signs, or installs.
param([switch] $MesaSoftwareProbe)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or -not (Test-Path -LiteralPath $env:RUNNER_TEMP)) {
    throw 'This rehearsal is only for the disposable hosted Windows runner.'
}

function Invoke-Checked([string] $Program, [string[]] $Arguments) {
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed (exit $LASTEXITCODE)." }
}

function Check-Revision([string] $Path, [string] $Expected) {
    $actual = git -C $Path rev-parse HEAD
    if ($LASTEXITCODE -ne 0 -or $actual -cne $Expected) {
        throw 'Unexpected pinned projectM source revision.'
    }
}

$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
Set-Location -LiteralPath $root
$build = Join-Path $root 'build/windows'
if (Test-Path -LiteralPath $build) { throw 'Expected a fresh job checkout, not pre-existing build output.' }
$scratch = Join-Path $env:RUNNER_TEMP ('ocf-eyes-open-' + [Guid]::NewGuid().ToString('N'))
New-Item -Path $scratch -ItemType Directory | Out-Null
$prefix = Join-Path $scratch 'prefix'
$projectM = '4967dc003e5206d7df3ff447287f7609c47d2343'
$evaluation = 'e8c311e86f4d8c082e96e02b6a33525034eee6d4'
$glewDigest = 'd4fc82893cfb00109578d0a1a2337fb8ca335b3ceccf97b97e5cc7f08e4353e1'

try {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    $vsJson = & $vswhere -products '*' -latest -version '[17.0,19.0)' -format json -utf8 -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 Microsoft.VisualStudio.Component.VC.CMake.Project
    if ($LASTEXITCODE -ne 0 -or -not $vsJson) { throw 'Visual Studio toolchain discovery failed.' }
    $installations = @($vsJson | ConvertFrom-Json)
    if ($installations.Count -ne 1 -or -not $installations[0].installationPath -or
        -not $installations[0].installationVersion) {
        throw 'Neither Visual Studio 2026 nor 2022 has the required x64 C++ and CMake tools.'
    }
    $vs = $installations[0].installationPath
    $major = ([version]$installations[0].installationVersion).Major
    $generatorName = switch ($major) {
        18 { 'Visual Studio 18 2026' }
        17 { 'Visual Studio 17 2022' }
        default { throw "Unsupported Visual Studio major version: $major." }
    }
    Import-Module (Join-Path $vs 'Common7/Tools/Microsoft.VisualStudio.DevShell.dll')
    Enter-VsDevShell -VsInstallPath $vs -SkipAutomaticLocation -DevCmdArguments '-arch=x64 -host_arch=x64' | Out-Null
    $capabilities = & cmake -E capabilities
    if ($LASTEXITCODE -ne 0 -or -not $capabilities) { throw 'Could not query CMake generators.' }
    if (($capabilities | ConvertFrom-Json).generators.name -notcontains $generatorName) {
        throw "CMake does not support the observed installed toolchain: $generatorName."
    }
    $generator = @('-G', $generatorName, '-A', 'x64', "-DCMAKE_GENERATOR_INSTANCE=$vs")
    Write-Output "Using $generatorName from the hosted runner image."
    & (Join-Path $PSScriptRoot 'run-eyes-open-motion-choice.ps1')
    Write-Output 'MSVC registry probe passed: separate process reopen and disposable key cleanup.'

    Invoke-Checked flutter @('pub', 'get', '--enforce-lockfile')
    $env:OCF_MAIN_PROJECTM_WINDOWS = '0'
    Invoke-Checked flutter @('build', 'windows', '--debug', '--no-pub')
    $cache = Join-Path $build 'x64/CMakeCache.txt'
    $bundle = Join-Path $build 'x64/runner/Debug'
    if (-not (Test-Path -LiteralPath (Join-Path $bundle 'ocf_preview.exe')) -or
        -not (Select-String -LiteralPath $cache -Pattern '^OCF_MAIN_PROJECTM_WINDOWS:BOOL=OFF$')) {
        throw 'Flag-off actual Flutter runner build was not confirmed.'
    }
    $baselineRenderer = Get-ChildItem -LiteralPath $bundle -File |
        Where-Object { $_.Name -match '^(lib)?(projectM-4|glew32).*\.dll$' }
    if ($baselineRenderer) { throw 'Flag-off Flutter bundle unexpectedly contains the optional renderer.' }
    Remove-Item -LiteralPath $build -Recurse -Force
    Write-Output 'Flag-off actual Flutter Runner compiled; no visualizer DLLs.'

    $archive = Join-Path $scratch 'glew-2.2.0.tgz'
    Invoke-Checked curl.exe @('--proto', '=https', '--proto-redir', '=https', '--max-time', '90',
        '-fsSL', 'https://github.com/nigels-com/glew/releases/download/glew-2.2.0/glew-2.2.0.tgz',
        '-o', $archive)
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash.ToLowerInvariant() -cne $glewDigest) {
        throw 'GLEW 2.2.0 archive SHA-256 differs.'
    }
    Invoke-Checked tar.exe @('-xzf', $archive, '-C', $scratch)
    $glewSource = Join-Path $scratch 'glew-2.2.0/build/cmake'
    $glewBuild = Join-Path $scratch 'glew-build'
    Invoke-Checked cmake (@('-S', $glewSource, '-B', $glewBuild) + $generator +
        @("-DCMAKE_INSTALL_PREFIX=$prefix", '-DBUILD_UTILS=OFF', '-DCMAKE_POLICY_VERSION_MINIMUM=3.5'))
    Invoke-Checked cmake @('--build', $glewBuild, '--config', 'Release', '--parallel', '3')
    Invoke-Checked cmake @('--install', $glewBuild, '--config', 'Release')

    $projectSource = Join-Path $scratch 'projectm'
    Invoke-Checked git @('clone', '--depth', '1', '--branch', 'v4.1.8',
        'https://github.com/projectM-visualizer/projectm.git', $projectSource)
    Check-Revision $projectSource $projectM
    Invoke-Checked git @('-C', $projectSource, '-c', 'protocol.file.allow=never',
        'submodule', 'update', '--init', '--depth', '1', '--', 'vendor/projectm-eval')
    Check-Revision (Join-Path $projectSource 'vendor/projectm-eval') $evaluation
    $projectBuild = Join-Path $scratch 'projectm-build'
    Invoke-Checked cmake (@('-S', $projectSource, '-B', $projectBuild) + $generator +
        @("-DCMAKE_INSTALL_PREFIX=$prefix", "-DCMAKE_PREFIX_PATH=$prefix",
          '-DENABLE_PLAYLIST=OFF', '-DENABLE_SYSTEM_PROJECTM_EVAL=OFF'))
    Invoke-Checked cmake @('--build', $projectBuild, '--config', 'Release', '--parallel', '3')
    Invoke-Checked cmake @('--install', $projectBuild, '--config', 'Release')

    $env:CMAKE_PREFIX_PATH = $prefix
    $env:OCF_MAIN_PROJECTM_WINDOWS = '1'
    $flagOnLog = Join-Path $scratch 'flutter-eyes-open-build.log'
    $previousNativeErrorPreference = $PSNativeCommandUseErrorActionPreference
    try {
        $PSNativeCommandUseErrorActionPreference = $false
        & flutter --verbose build windows --debug --no-pub --dart-define=OCF_MAIN_PROJECTM_WINDOWS=true *> $flagOnLog
        $flagOnExit = $LASTEXITCODE
    } finally {
        $PSNativeCommandUseErrorActionPreference = $previousNativeErrorPreference
    }
    if ($flagOnExit -ne 0) {
        # Flutter's usual summary filters the underlying cmake_install error.
        Select-String -LiteralPath $flagOnLog -Pattern 'CMake Error|file INSTALL|cmake_install\.cmake' -Context 1,5 |
            ForEach-Object { Write-Output $_.ToString() }
        Get-Content -LiteralPath $flagOnLog -Tail 160
        throw "Flag-on Flutter Runner build failed (exit $flagOnExit)."
    }
    if (-not (Test-Path -LiteralPath (Join-Path $bundle 'ocf_preview.exe')) -or
        -not (Select-String -LiteralPath $cache -Pattern '^OCF_MAIN_PROJECTM_WINDOWS:BOOL=ON$')) {
        throw 'Flag-on actual Flutter runner build was not confirmed.'
    }
    foreach ($name in @('^(lib)?projectM-4.*\.dll$', '^(lib)?glew32.*\.dll$')) {
        $inputs = @(Get-ChildItem -LiteralPath (Join-Path $prefix 'bin') -File | Where-Object { $_.Name -match $name })
        $packaged = @(Get-ChildItem -LiteralPath $bundle -File | Where-Object { $_.Name -match $name })
        if ($inputs.Count -ne 1 -or $packaged.Count -ne 1 -or $inputs[0].Name -cne $packaged[0].Name) {
            throw 'Verified Flutter bundle did not stage each exact renderer DLL name once.'
        }
        if ((Get-FileHash -LiteralPath $inputs[0].FullName -Algorithm SHA256).Hash -cne
            (Get-FileHash -LiteralPath $packaged[0].FullName -Algorithm SHA256).Hash) {
            throw "Renderer library bytes changed during bundle install: $($inputs[0].Name)."
        }
    }
    Write-Output 'Flag-on actual Flutter Runner compiled with bundled renderer. No app launched.'

    $probeBuild = Join-Path $scratch 'probe-build'
    $probeRun = Join-Path $scratch 'probe-run'
    Invoke-Checked cmake (@('-S', (Join-Path $PSScriptRoot 'wgl'), '-B', $probeBuild) +
        $generator + @("-DCMAKE_PREFIX_PATH=$prefix", "-DCMAKE_INSTALL_PREFIX=$probeRun"))
    Invoke-Checked cmake @('--build', $probeBuild, '--config', 'Release', '--parallel', '2')
    Invoke-Checked cmake @('--install', $probeBuild, '--config', 'Release')
    $stdoutPath = Join-Path $scratch 'probe.stdout'
    $stderrPath = Join-Path $scratch 'probe.stderr'
    $probe = Start-Process -FilePath (Join-Path $probeRun 'ocf_eyes_open_wgl_probe.exe') -NoNewWindow -PassThru -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
    if (-not $probe.WaitForExit(30000)) {
        Stop-Process -Id $probe.Id -Force -ErrorAction SilentlyContinue
        throw 'WGL native probe exceeded its 30-second runtime bound.'
    }
    $probe.WaitForExit()
    $stdout = Get-Content -Raw -LiteralPath $stdoutPath
    $stderr = Get-Content -Raw -LiteralPath $stderrPath
    if ($stdout) { Write-Output $stdout }
    if ($stderr) { Write-Output $stderr }
    $knownCapability = '^WGL_UNAVAILABLE: (Microsoft generic software OpenGL pixel format|OpenGL 1\.0-only graphics driver|required WGL core context or pbuffer extensions absent|requested offscreen RGBA pbuffer format is unavailable|driver cannot provide an OpenGL 3\.3 core context|driver reports a version earlier than OpenGL 3\.3)\s*$'
    if ($probe.ExitCode -eq 77 -and $stdout -match $knownCapability) {
        Write-Output '::notice::WGL rendering was not exercised: hosted driver lacks a required capability. Compilation and registry smoke passed; Windows render QA remains open.'
    } elseif ($probe.ExitCode -eq 0 -and $stdout -match '^WGL_RENDERED:') {
        Write-Output 'Synthetic native WGL probe passed. Full Flutter playback, Original catalog and real-device QA were not exercised.'
    } else {
        throw "Unexpected WGL native probe result (exit $($probe.ExitCode))."
    }
    if ($MesaSoftwareProbe) {
        & (Join-Path $PSScriptRoot 'run-eyes-open-mesa-probe.ps1') -ProbeRun $probeRun -Scratch $scratch
    }
    Invoke-Checked git @('diff', '--exit-code', '--', 'pubspec.yaml', 'pubspec.lock', 'CHANGELOG.md')
} finally {
    Remove-Item -LiteralPath $scratch -Recurse -Force
    if (Test-Path -LiteralPath $build) { Remove-Item -LiteralPath $build -Recurse -Force }
}
