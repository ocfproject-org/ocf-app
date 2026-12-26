# SPDX-License-Identifier: Apache-2.0
#Requires -Version 7.0
param([Parameter(Mandatory)][string]$Setup,[Parameter(Mandatory)][string]$Probe)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# Never run this account creation script on a person's computer.
if ($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
    $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or $env:GITHUB_EVENT_NAME -cne 'pull_request' -or
    $env:GITHUB_JOB -cne 'native-proof' -or $env:GITHUB_WORKFLOW_REF -notlike 'ocfproject-org/ocf-app/.github/workflows/windows-native-reminder-candidate.yml@refs/pull/*/merge') { throw 'Only this dedicated ephemeral hosted PR job may create a disposable standard user.' }
$unique = [Guid]::NewGuid().ToString('N')
$name = 'OCFR' + $unique.Substring(0,10)
$root = Join-Path $env:PUBLIC ('ocf-reminder-qa-' + $unique)
$a = $null
$child = $null
try {
    $null = New-Item -ItemType Directory -Path $root
    Copy-Item -LiteralPath $Setup -Destination (Join-Path $root 'candidate.exe')
    Copy-Item -LiteralPath $Probe -Destination (Join-Path $root 'probe.exe')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'standard-user.ps1') -Destination (Join-Path $root 'qa.ps1')
    $pass = ConvertTo-SecureString ('Ocf!' + [Guid]::NewGuid().ToString('N') + '6x') -AsPlainText -Force
    $a = New-LocalUser -Name $name -Password $pass -Description 'OCF disposable hosted native reminder QA'
    $users = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
    if (!(Get-LocalGroupMember -SID $users | Where-Object SID -eq $a.SID)) { Add-LocalGroupMember -SID $users -Member $a }
    $acl = Get-Acl -LiteralPath $root
    $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($a.SID,'ReadAndExecute','ContainerInherit,ObjectInherit','None','Allow'))
    Set-Acl -LiteralPath $root -AclObject $acl
    $creds = [PSCredential]::new("$env:COMPUTERNAME\$name",$pass)
    $argsLine = '-NoLogo -NoProfile -NonInteractive -File "{0}\qa.ps1" -Setup "{0}\candidate.exe" -Probe "{0}\probe.exe" -ExpectedSid {1}' -f $root, $a.SID.Value
    $stdout = Join-Path $root 'standard.log'; $stderr = Join-Path $root 'standard.err'
    $child = Start-Process -FilePath (Join-Path $PSHOME 'pwsh.exe') -ArgumentList $argsLine -Credential $creds -LoadUserProfile -UseNewEnvironment -WorkingDirectory $root -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    if (!$child.WaitForExit(240000)) { throw 'Native standard-user probe timed out.' }
    Get-Content -LiteralPath $stdout,$stderr | Write-Host
    if ($child.ExitCode -ne 0) { throw "Native standard-user proof failed ($($child.ExitCode)); no runtime admission." }
} finally {
    if ($child -and !$child.HasExited) { Stop-Process -Id $child.Id -Force }
    if ($a) { Remove-LocalUser -SID $a.SID }
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
