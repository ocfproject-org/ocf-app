# SPDX-License-Identifier: Apache-2.0
# Normal alternate local logon. No token tampering, UAC changes, or user VM.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ExactZip,
    [Parameter(Mandatory)][ValidatePattern('^[a-f0-9]{64}$')][string]$ExactZipSha256
)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
    $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or
    $env:GITHUB_EVENT_NAME -cne 'pull_request' -or
    $env:GITHUB_HEAD_REF -cne 'qa/windows-portable-standard-user' -or
    $env:GITHUB_BASE_REF -cne 'qa/windows-portable-locale-frozen') {
    throw 'Standard-user provisioning is limited to the dedicated disposable hosted workflow.'
}
if ((Get-FileHash -LiteralPath $ExactZip -Algorithm SHA256).Hash.ToLowerInvariant() -cne $ExactZipSha256) {
    throw 'The exact previously verified package changed.'
}
$root = Join-Path $env:RUNNER_TEMP ("ocf-windows-standard-" + [Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root
$name = 'ocfqa' + [Guid]::NewGuid().ToString('N').Substring(0, 10)
$localAccount = $null
$child = $null
$password = $null
try {
    $extract = Join-Path $root 'app'
    Expand-Archive -LiteralPath $ExactZip -DestinationPath $extract
    $harness = Join-Path $root 'locale-smoke.ps1'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'windows-portable-standard-child.ps1') -Destination $harness
    $password = ConvertTo-SecureString ('Ocf!' + [Guid]::NewGuid().ToString('N') + 'z5') -Force -AsPlainText
    $localAccount = New-LocalUser -Name $name -Password $password -Description 'OCF disposable standard-user UI smoke'
    $accountSid = $localAccount.SID
    $usersSid = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
    if (-not (Get-LocalGroupMember -SID $usersSid | Where-Object { $_.SID -eq $accountSid })) {
        Add-LocalGroupMember -SID $usersSid -Member $localAccount
    }
    # Grant only read/execute on this scratch tree. Never change desktop/UAC/LSA
    # policy, add the account to Admins, or persist its password.
    $acl = Get-Acl -LiteralPath $root
    $rule = [Security.AccessControl.FileSystemAccessRule]::new(
        $accountSid, 'ReadAndExecute', 'ContainerInherit,ObjectInherit', 'None', 'Allow'
    )
    $acl.AddAccessRule($rule)
    Set-Acl -LiteralPath $root -AclObject $acl
    $credential = [PSCredential]::new("$env:COMPUTERNAME\$name", $password)
    $stdout = Join-Path $root 'stdout.txt'
    $stderr = Join-Path $root 'stderr.txt'
    $argsLine = '-NoLogo -NoProfile -NonInteractive -File "{0}" -ExpectedSid "{1}" -ProgramPath "{2}"' -f
        $harness, $accountSid.Value, (Join-Path $extract 'ocf_preview.exe')
    # The child receives a machine-only environment, not the build step's
    # environment or credentials. The account password exists only in memory.
    $childArgs = @{
        FilePath = "$env:SystemRoot/System32/WindowsPowerShell/v1.0/powershell.exe"
        ArgumentList = $argsLine
        Credential = $credential
        LoadUserProfile = $true
        UseNewEnvironment = $true
        WorkingDirectory = $root
        PassThru = $true
        RedirectStandardOutput = $stdout
        RedirectStandardError = $stderr
    }
    $child = Start-Process @childArgs
    if (!$child.WaitForExit(180000)) { throw 'Standard-user smoke exceeded its bounded test time.' }
    Get-Content -LiteralPath $stdout | Write-Output
    if ($child.ExitCode -ne 0) {
        # Avoid repeating machine paths or unrelated shell diagnostics.
        throw 'Standard-user child did not complete the window+locale checks.'
    }
} finally {
    if ($child -and !$child.HasExited) {
        # Terminate only the owned probe process and its test descendants.
        & "$env:SystemRoot/System32/taskkill.exe" /pid $child.Id /t /f | Out-Null
    }
    if ($localAccount) {
        $profile = Get-CimInstance -ClassName Win32_UserProfile -Filter "SID = '$($localAccount.SID.Value)'"
        try {
            if ($profile -and !$profile.Loaded -and !$profile.Special) {
                $profile | Remove-CimInstance
            }
        } finally {
            Remove-LocalUser -SID $localAccount.SID
        }
    }
    if ($password) { $password.Dispose() }
    Remove-Item -LiteralPath $root -Recurse -Force
}
