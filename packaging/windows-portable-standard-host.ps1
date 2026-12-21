# SPDX-License-Identifier: Apache-2.0
# Normal alternate local logon. No token tampering, UAC changes, or user VM.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ExactZip,
    [Parameter(Mandatory)][ValidatePattern('^[a-f0-9]{64}$')][string]$ExactZipSha256
)
$ErrorActionPreference = 'Stop'
$catalog = $env:GITHUB_HEAD_REF -ceq 'qa/windows-portable-catalog-route' -and
    $env:GITHUB_BASE_REF -ceq 'qa/windows-portable-keyboard'
$info = $env:GITHUB_HEAD_REF -ceq 'qa/windows-portable-info-route' -and
    $env:GITHUB_BASE_REF -ceq 'qa/windows-portable-catalog-route'
$settings = ($env:GITHUB_HEAD_REF -ceq 'qa/windows-portable-settings-route' -and
    $env:GITHUB_BASE_REF -ceq 'qa/windows-portable-info-route') -or
    ($env:GITHUB_HEAD_REF -ceq 'qa/windows-portable-settings-product' -and
     $env:GITHUB_BASE_REF -ceq 'qa/windows-portable-settings-route')
$keyboard = $catalog -or $info -or $settings -or ($env:GITHUB_HEAD_REF -ceq 'qa/windows-portable-keyboard' -and
    $env:GITHUB_BASE_REF -ceq 'qa/windows-portable-standard-user')
$standard = $env:GITHUB_HEAD_REF -ceq 'qa/windows-portable-standard-user' -and
    $env:GITHUB_BASE_REF -ceq 'qa/windows-portable-locale-frozen'
if ($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
    $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or
    $env:GITHUB_EVENT_NAME -cne 'pull_request' -or !($keyboard -or $standard)) {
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
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'windows-portable-standard-accessibility.cs') -Destination $root
    if ($catalog -or $info -or $settings) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'windows-portable-catalog-markers.json') -Destination $root
    }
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
    $missedCases = @()
    $cases = if ($keyboard) { @('settings-picker') } else { @('en-US', 'es-MX', 'pt-BR', 'settings-picker') }
    foreach ($case in $cases) {
        $tag = if ($case -ceq 'settings-picker') { 'en-US' } else { $case }
        foreach ($mode in @('configure', 'launch')) {
            $stdout = Join-Path $root "$tag-$mode.stdout"
            $stderr = Join-Path $root "$tag-$mode.stderr"
            $argsLine = '-NoLogo -NoProfile -NonInteractive -File "{0}" -ExpectedSid "{1}" -ProgramPath "{2}" -Locale "{3}"' -f
                $harness, $accountSid.Value, (Join-Path $extract 'ocf_preview.exe'), $tag
            if ($mode -ceq 'configure') { $argsLine += ' -ConfigureOnly' }
            elseif ($case -ceq 'settings-picker') {
                $argsLine += ' -VerifyPicker'
                if ($keyboard) { $argsLine += ' -KeyboardPicker' }
                if ($catalog) { $argsLine += ' -CatalogReader' }
                if ($info) { $argsLine += ' -InfoReader' }
                if ($settings) { $argsLine += ' -SettingsReader' }
            }
            # Each child is a genuine profile-loaded local logon with no
            # inherited build environment or external credentials.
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
            $timeoutMs = if ($case -ceq 'settings-picker' -and $mode -ceq 'launch') { 570000 } else { 75000 }
            if (!$child.WaitForExit($timeoutMs)) {
                throw "The $case $mode standard-user probe exceeded its bounded time."
            }
            Get-Content -LiteralPath $stdout | Write-Output
            if ($child.ExitCode -ne 0) {
                $failure = Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
                foreach ($phase in @(
                    'Standard user token was not proven before launch',
                    'Administrators group is in the token',
                    'The standard user token must have medium integrity',
                    'The disposable Windows user did not load a normal profile',
                    'Windows profile did not select',
                    'The exact extracted ZIP did not open its Preview window',
                    'The opened app window is not owned by the proven disposable standard account',
                    'Mounted accessibility evidence did not verify',
                    'Cannot overwrite variable HOME',
                    'Normal Settings picker control was unavailable',
                    'Normal Settings picker did not render es captions',
                    'Normal Settings picker did not render pt-BR captions',
                    'Normal process restart did not preserve',
                    'Keyboard probe could not activate the verified own OCF window',
                    'Keyboard probe lost verified own-window focus or Windows rejected input',
                    'Keyboard probe could not focus the exact required control: es Settings tab',
                    'Keyboard probe could not focus the exact required control: es language dropdown',
                    'Keyboard probe could not focus the exact required control: es language option',
                    'Keyboard probe could not focus the exact required control: pt-BR Settings tab',
                    'Keyboard probe could not focus the exact required control: pt-BR language dropdown',
                    'Keyboard probe could not focus the exact required control: pt-BR language option',
                    'Keyboard probe could not focus the exact required control: es Listen tab',
                    'Keyboard probe could not focus the exact required control: pt-BR Listen tab',
                    'Keyboard probe could not focus the exact required control: es Browse official recordings',
                    'Keyboard probe could not focus the exact required control: pt-BR Browse official recordings',
                    'Keyboard probe could not focus the exact required control: es standalone Preparation',
                    'Keyboard probe could not focus the exact required control: pt-BR standalone Preparation',
                    'Keyboard probe could not focus the exact required control: es packaged Preparation reader',
                    'Keyboard probe could not focus the exact required control: pt-BR packaged Preparation reader',
                    'Packaged text route lost verified own-window focus',
                    'Packaged text route could not focus the verified search field',
                    'Packaged text route could not verify es ordered Clear Zone cues',
                    'Packaged text route could not verify pt-BR ordered Clear Zone cues',
                    'Packaged text route could not verify es Preparation opening',
                    'Packaged text route could not verify pt-BR Preparation opening'
                )) {
                    if ($failure -and $failure.Contains($phase)) { Write-Warning $phase }
                }
                $missedCases += "$case/$mode"
                break
            }
        }
    }
    if ($missedCases.Count) {
        throw ("Standard-user evidence incomplete: " + ($missedCases -join ', '))
    }
} finally {
    try {
        if ($child -and !$child.HasExited) {
            # Terminate only the owned probe process and its test descendants.
            & "$env:SystemRoot/System32/taskkill.exe" /pid $child.Id /t /f | Out-Null
            $null = $child.WaitForExit(5000)
        }
        if ($localAccount) {
            $sidValue = $localAccount.SID.Value
            $program = Join-Path $root 'app/ocf_preview.exe'
            try {
                Get-CimInstance -ClassName Win32_Process -Filter "Name = 'ocf_preview.exe'" |
                    Where-Object { $_.ExecutablePath -ieq $program } |
                    ForEach-Object {
                        $owner = Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid
                        if ($owner.ReturnValue -eq 0 -and $owner.Sid -ceq $sidValue) {
                            Stop-Process -Id $_.ProcessId -Force
                        }
                    }
                $deadline = [DateTime]::UtcNow.AddSeconds(8)
                do {
                    $profile = Get-CimInstance -ClassName Win32_UserProfile -Filter "SID = '$sidValue'"
                    if (!$profile -or !$profile.Loaded) { break }
                    Start-Sleep -Milliseconds 300
                } until ([DateTime]::UtcNow -ge $deadline)
                if ($profile -and !$profile.Special) {
                    if ($profile.Loaded) {
                        throw 'The owned temporary profile is still loaded; the disposable runner will be destroyed.'
                    }
                    $profile | Remove-CimInstance
                }
            } finally {
                Remove-LocalUser -SID $localAccount.SID
            }
        }
    } finally {
        if ($password) { $password.Dispose() }
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
