# SPDX-License-Identifier: Apache-2.0
# No extra tooling requirement for an ordinary unmarked local Windows build.
param([Parameter(Mandatory)][string]$Bundle)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$guided = Join-Path $Bundle 'data\ocf_guided'
if ($null -ne (Get-Item -LiteralPath $guided -Force -ErrorAction SilentlyContinue)) { throw 'Ordinary Windows installer rejects marked/stale guided assets.' }
$runner = Get-Item -LiteralPath (Join-Path $Bundle 'ocf_preview.exe')
if ($runner.Length -le 0 -or $runner.Length -gt 128MB -or
    ($runner.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Invalid ordinary Windows runner.' }
$bytes = [IO.File]::ReadAllBytes($runner.FullName)
if ([Text.Encoding]::ASCII.GetString($bytes).Contains('org.ocfproject.ocf/desktop-guided-native')) {
    throw 'Ordinary Windows installer rejects marked native desktop host.'
}
