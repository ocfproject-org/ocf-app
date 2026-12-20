# SPDX-License-Identifier: Apache-2.0
# x64 Visual Studio Developer PowerShell; uses disposable fixtures, no assets.
$ErrorActionPreference = 'Stop'
if (-not $IsWindows -or -not (Get-Command cl.exe -ErrorAction SilentlyContinue)) {
    throw 'Use x64 Visual Studio Developer PowerShell.'
}
$Scope = [Guid]::NewGuid().ToString('N')
$Scratch = Join-Path $env:RUNNER_TEMP "ocf-original-smoke-$Scope"
$runner = Join-Path $PSScriptRoot '../runner'
$existing = Join-Path $Scratch 'real-cache/Milkdrop-Original'
$linked = @(
    (Join-Path $Scratch 'junction'),
    (Join-Path $Scratch 'nested-cache/Milkdrop-Original')
)
New-Item -Path $existing, (Join-Path $Scratch 'nested-cache') -ItemType Directory | Out-Null
Push-Location $Scratch
try {
    New-Item -Path $linked[0] -ItemType Junction -Target (Split-Path -Parent $existing) | Out-Null
    New-Item -Path $linked[1] -ItemType Junction -Target $existing | Out-Null
    $defines = @('/nologo', '/std:c++17', '/EHsc', '/W4', '/WX', '/DNOMINMAX', '/D_WIN32_WINNT=0x0A00', '/DUNICODE', '/D_UNICODE')
    & cl.exe @defines (Join-Path $PSScriptRoot 'eyes_open_original_cache_policy_test.cpp') '/Fe:policy.exe'
    if ($LASTEXITCODE -ne 0) { throw 'Portable Original cache policy did not compile.' }
    & .\policy.exe
    if ($LASTEXITCODE -ne 0) { throw "Portable Original cache policy failed (exit $LASTEXITCODE)." }
    & cl.exe @defines (Join-Path $PSScriptRoot 'eyes_open_original_cache_test.cpp') `
        (Join-Path $runner 'eyes_open_original_cache.cpp') '/Fe:cache.exe' bcrypt.lib advapi32.lib
    if ($LASTEXITCODE -ne 0) { throw 'Native Windows Original cache reader did not compile.' }
    & .\cache.exe $Scratch $Scope
    if ($LASTEXITCODE -ne 0) { throw "Native Windows Original cache reader failed (exit $LASTEXITCODE)." }
} finally {
    Pop-Location
    $OwnedKey = "HKCU:\Software\OCF Original Cache Smoke\$Scope"
    if (Test-Path -LiteralPath $OwnedKey) { Remove-Item -LiteralPath $OwnedKey -Recurse -Force }
    foreach ($junction in $linked) {
        if (Test-Path -LiteralPath $junction) { [IO.Directory]::Delete($junction) }
    }
    Remove-Item -LiteralPath $Scratch -Recurse -Force
}
