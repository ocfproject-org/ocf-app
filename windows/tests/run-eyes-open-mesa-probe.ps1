# SPDX-License-Identifier: Apache-2.0
# Disposable CI only. Never deploy to Windows, a Flutter bundle or a release.
param(
    [Parameter(Mandatory)] [string] $ProbeRun,
    [Parameter(Mandatory)] [string] $Scratch
)
$ErrorActionPreference = 'Stop'
if (-not $IsWindows -or $env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_OS -ne 'Windows') {
    throw 'Mesa rehearsal is permitted only on a disposable GitHub-hosted Windows runner.'
}

# Mesa upstream documents app-local llvmpipe:
# https://docs.mesa3d.org/drivers/llvmpipe.html#windows
# Versioned third-party build: https://github.com/pal1000/mesa-dist-win/releases/tag/25.3.6
$size = 66716214
$sha = 'ca56d92bb2254a9a25557c95cfe27f02071a77b26daff4cbf9bc125ed3347fb5'
$url = 'https://github.com/pal1000/mesa-dist-win/releases/download/25.3.6/mesa3d-25.3.6-release-msvc.7z'
$archive = Join-Path $Scratch 'mesa-ci.7z'
$extract = Join-Path $Scratch 'mesa-extract'
$run = Join-Path $Scratch 'mesa-probe-only'
New-Item -Path $extract, $run -ItemType Directory | Out-Null
& curl.exe --proto '=https' --proto-redir '=https' --max-time 100 --max-filesize $size -fsSL $url -o $archive
if ($LASTEXITCODE -ne 0 -or (Get-Item -LiteralPath $archive).Length -ne $size -or
    (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash.ToLowerInvariant() -cne $sha) {
    throw 'Pinned Windows Mesa archive size or SHA-256 differs.'
}
$mesaFiles = @('opengl32.dll', 'libgallium_wgl.dll')
& 7z.exe x '-y' "-o$extract" $archive @($mesaFiles | ForEach-Object { "x64/$_" }) | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Selected Mesa x64 libraries could not be extracted.' }
foreach ($file in @('ocf_eyes_open_wgl_probe.exe', 'projectM-4.dll', 'glew32.dll')) {
    Copy-Item -LiteralPath (Join-Path $ProbeRun $file) -Destination $run
}
foreach ($file in $mesaFiles) {
    Copy-Item -LiteralPath (Join-Path $extract "x64/$file") -Destination $run
}

$previous = $env:GALLIUM_DRIVER
try {
    $env:GALLIUM_DRIVER = 'llvmpipe'
    $stdoutPath = Join-Path $Scratch 'mesa.stdout'
    $stderrPath = Join-Path $Scratch 'mesa.stderr'
    $probe = Start-Process -FilePath (Join-Path $run 'ocf_eyes_open_wgl_probe.exe') `
        -ArgumentList '--expect-mesa-llvmpipe' -WorkingDirectory $run -NoNewWindow -PassThru `
        -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
    if (-not $probe.WaitForExit(30000)) {
        Stop-Process -Id $probe.Id -Force -ErrorAction SilentlyContinue
        throw 'Mesa WGL probe exceeded its 30-second runtime bound.'
    }
    $probe.WaitForExit()
    $stdout = Get-Content -Raw -LiteralPath $stdoutPath
    $stderr = Get-Content -Raw -LiteralPath $stderrPath
    if ($stdout) { Write-Output $stdout }
    if ($stderr) { Write-Output $stderr }
    if ($probe.ExitCode -ne 0 -or $stdout -cnotmatch '(?m)^WGL_LLVMPIPE: llvmpipe \(' -or
        $stdout -cnotmatch '(?m)^WGL_RENDERED:') {
        throw "Explicit Mesa rehearsal failed (exit $($probe.ExitCode)); not a driver skip."
    }
    Write-Output 'Pinned app-local Mesa llvmpipe rendered moving projectM frames. No Windows hardware, Flutter playback, or Original gallery verification.'
} finally {
    $env:GALLIUM_DRIVER = $previous
}
