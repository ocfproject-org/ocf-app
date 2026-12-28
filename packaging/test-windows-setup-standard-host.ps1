#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BaselineSetup,
    [Parameter(Mandatory)][string]$CandidateSetup,
    [Parameter(Mandatory)][string]$CandidateZip,
    [Parameter(Mandatory)][ValidatePattern('^0[.]1[.]0-alpha[.][1-9][0-9]{0,8}[+][1-9][0-9]{0,8}$')][string]$CandidateVersion,
    [ValidatePattern('^0[.]1[.]0-alpha[.][1-9][0-9]{0,8}[+][1-9][0-9]{0,8}$')][string]$BaselineVersion = '0.1.0-alpha.238+238',
    [switch]$ProjectMRehearsal,
    [string]$ReplacementProjectM
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$production = $env:GITHUB_REF -ceq 'refs/heads/main' -and $env:GITHUB_JOB -ceq 'windows-setup' -and
    $env:GITHUB_WORKFLOW_REF -ceq 'ocfproject-org/ocf-app/.github/workflows/app-release-candidates.yml@refs/heads/main'
$rehearsal = $env:GITHUB_REF -ceq 'refs/heads/test/windows-setup-release-integration' -and $env:GITHUB_JOB -ceq 'standard-account' -and
    $env:GITHUB_WORKFLOW_REF -ceq 'ocfproject-org/ocf-app/.github/workflows/windows-setup-rehearsal.yml@refs/heads/test/windows-setup-release-integration'
$rehearsal273 = $env:GITHUB_REF -ceq 'refs/heads/test/windows-setup-alpha273-20261224' -and $env:GITHUB_JOB -ceq 'standard-account' -and
    $env:GITHUB_WORKFLOW_REF -ceq 'ocfproject-org/ocf-app/.github/workflows/windows-setup-alpha273-rehearsal.yml@refs/heads/test/windows-setup-alpha273-20261224'
$activationRehearsal = $env:GITHUB_REF -ceq 'refs/heads/fix/release-windows-setup-activation-20261224' -and $env:GITHUB_JOB -ceq 'windows-setup' -and
    $env:GITHUB_WORKFLOW_REF -ceq 'ocfproject-org/ocf-app/.github/workflows/app-release-candidates.yml@refs/heads/fix/release-windows-setup-activation-20261224'
$localeActivationRehearsal = $env:GITHUB_REF -ceq 'refs/heads/fix/release-desktop-locale-activation-20261224' -and $env:GITHUB_JOB -ceq 'windows-setup' -and
    $env:GITHUB_WORKFLOW_REF -ceq 'ocfproject-org/ocf-app/.github/workflows/app-release-candidates.yml@refs/heads/fix/release-desktop-locale-activation-20261224'
$oldProjectM = $env:GITHUB_HEAD_REF -ceq 'supervisor/windows-projectm-production-rehearsal' -and
    $env:GITHUB_WORKFLOW_REF -cmatch '^ocfproject-org/ocf-app/[.]github/workflows/windows-projectm-package-rehearsal[.]yml@refs/pull/[0-9]+/merge$' -and
    $CandidateVersion -ceq '0.1.0-alpha.350+60001' -and $BaselineVersion -ceq '0.1.0-alpha.349+349'
$offlineProjectM = $env:GITHUB_HEAD_REF -ceq 'supervisor/windows-renderer-distribution-prerequisites' -and
    $env:GITHUB_WORKFLOW_REF -cmatch '^ocfproject-org/ocf-app/[.]github/workflows/windows-projectm-offline-package-rehearsal[.]yml@refs/pull/[0-9]+/merge$' -and
    $CandidateVersion -ceq '0.1.0-alpha.355+60002' -and $BaselineVersion -ceq '0.1.0-alpha.353+353'
$projectmRehearsal = $ProjectMRehearsal -and $env:GITHUB_EVENT_NAME -ceq 'pull_request' -and
    $env:GITHUB_JOB -ceq 'windows-package-proof' -and ($oldProjectM -or $offlineProjectM)
if (($ProjectMRehearsal -and (!$projectmRehearsal -or !(Test-Path -LiteralPath $ReplacementProjectM -PathType Leaf))) -or
    (!$ProjectMRehearsal -and $ReplacementProjectM)) { throw 'Replacement DLL allowed only in held ProjectM rehearsal.' }
if ($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
    $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or
    !(($env:GITHUB_EVENT_NAME -ceq 'push' -and ($production -or $rehearsal -or $rehearsal273 -or $activationRehearsal -or $localeActivationRehearsal)) -or $projectmRehearsal)) {
    throw 'Create a standard account only on the dedicated ephemeral hosted job.'
}
$unique = [Guid]::NewGuid().ToString('N')
$name = 'OCFQA' + $unique.Substring(0, 10)
$root = Join-Path $env:PUBLIC ('ocf-setup-qa-' + $unique)
$a = $null
$child = $null
try {
    $null = New-Item -ItemType Directory -Path $root
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'test-windows-setup.ps1') -Destination (Join-Path $root 'qa.ps1')
    Copy-Item -LiteralPath $BaselineSetup -Destination (Join-Path $root 'baseline.exe')
    Copy-Item -LiteralPath $CandidateSetup -Destination (Join-Path $root 'candidate.exe')
    Copy-Item -LiteralPath $CandidateZip -Destination (Join-Path $root 'candidate.zip')
    if ($projectmRehearsal) {
        Copy-Item -LiteralPath $ReplacementProjectM -Destination (Join-Path $root 'compatible-projectM-4.dll')
    }
    $pass = ConvertTo-SecureString ('Ocf!' + [Guid]::NewGuid().ToString('N') + '6x') -AsPlainText -Force
    $a = New-LocalUser -Name $name -Password $pass -Description 'OCF disposable hosted Setup QA'
    $users = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
    if (!(Get-LocalGroupMember -SID $users | Where-Object SID -eq $a.SID)) {
        Add-LocalGroupMember -SID $users -Member $a
    }
    $acl = Get-Acl -LiteralPath $root
    $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
        $a.SID, 'ReadAndExecute', 'ContainerInherit,ObjectInherit', 'None', 'Allow'))
    Set-Acl -LiteralPath $root -AclObject $acl
    $creds = [PSCredential]::new("$env:COMPUTERNAME\$name", $pass)
    $argsLine = '-NoLogo -NoProfile -NonInteractive -File "{0}\qa.ps1" -BaselineSetup "{0}\baseline.exe" -CandidateSetup "{0}\candidate.exe" -CandidateZip "{0}\candidate.zip" -BaselineVersion {3} -CandidateVersion {2} -ExpectedStandardSid {1}' -f $root, $a.SID.Value, $CandidateVersion, $BaselineVersion
    if ($projectmRehearsal) {
        $argsLine += ' -ProjectMRehearsal -ReplacementProjectM "{0}\compatible-projectM-4.dll"' -f $root
    }
    $stdout = Join-Path $root 'standard.log'
    $stderr = Join-Path $root 'standard.err'
    $child = Start-Process -FilePath (Join-Path $PSHOME 'pwsh.exe') -ArgumentList $argsLine -Credential $creds -LoadUserProfile -UseNewEnvironment -WorkingDirectory $root -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $timeoutMs = if ($projectmRehearsal) { 300000 } else { 180000 }
    if (!$child.WaitForExit($timeoutMs)) { throw 'Standard-user smoke did not complete within its bounded test time.' }
    Get-Content -LiteralPath $stdout, $stderr | Write-Host
    if ($child.ExitCode -ne 0) { throw "Standard-user smoke failed with code $($child.ExitCode)." }
} finally {
    if ($child -and !$child.HasExited) { Stop-Process -Id $child.Id -Force }
    if ($a) { Remove-LocalUser -SID $a.SID }
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
