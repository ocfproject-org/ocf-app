# SPDX-License-Identifier: Apache-2.0
# Run in an x64 Visual Studio Developer PowerShell. No preset/audio/device data.
$ErrorActionPreference = 'Stop'
$Source = Join-Path $PSScriptRoot 'eyes_open_motion_choice_store_test.cpp'
if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue)) {
    throw 'Use an x64 Visual Studio Developer PowerShell with cl.exe available.'
}
$Scope = [Guid]::NewGuid().ToString('N')
$Scratch = Join-Path ([IO.Path]::GetTempPath()) "ocf-motion-smoke-$Scope"
$Binary = Join-Path $Scratch 'motion-choice.exe'
New-Item -Path $Scratch -ItemType Directory | Out-Null
Push-Location $Scratch
try {
    & cl.exe /nologo /std:c++17 /EHsc /W4 /WX /D_WIN32_WINNT=0x0A00 /DUNICODE /D_UNICODE $Source "/Fe:$Binary" advapi32.lib
    if ($LASTEXITCODE -ne 0) { throw 'Motion choice smoke did not compile.' }
    foreach ($State in @('initial', 'accept', 'reopen')) {
        & $Binary $Scope $State
        if ($LASTEXITCODE -ne 0) { throw "Motion choice smoke failed at $State." }
    }
    & $Binary $Scope clean
    if ($LASTEXITCODE -ne 0) { throw 'Motion choice smoke cleanup check failed.' }
    Write-Output 'Native first choice, malformed cache rejection, concurrent acceptance, and process reopen passed.'
} finally {
    Pop-Location
    $OwnedKey = "HKCU:\Software\OCF Motion Smoke\$Scope"
    if (Test-Path -LiteralPath $OwnedKey) { Remove-Item -LiteralPath $OwnedKey -Recurse -Force }
    Remove-Item -LiteralPath $Scratch -Recurse -Force
}
