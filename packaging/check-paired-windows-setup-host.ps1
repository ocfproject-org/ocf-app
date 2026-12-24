#Requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Work,[Parameter(Mandatory)][string]$Evidence)
$ErrorActionPreference='Stop'
if ($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
    $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or
    $env:GITHUB_EVENT_NAME -cne 'push' -or
    $env:GITHUB_REF -cne 'refs/heads/qa/windows-copy-verified-setup-20261224') {
    throw 'Only the dedicated disposable hosted Windows run can create a test account.'
}
$unique = [Guid]::NewGuid().ToString('N')
$root = Join-Path $env:PUBLIC ('ocf-paired-qa-' + $unique)
$name = 'ocfqa' + $unique.Substring(0,10)
$user = $null
$worker = $null
$secret = $null
try {
    $null = New-Item -ItemType Directory -Path $root
    foreach ($nameFile in @('a.exe','b.exe','probe.ps1','accessibility.cs')) {
        Copy-Item -LiteralPath (Join-Path $Work $nameFile) -Destination $root
    }
    $secret = ConvertTo-SecureString ('Ocf!' + [Guid]::NewGuid().ToString('N') + '9x') -AsPlainText -Force
    $user = New-LocalUser -Name $name -Password $secret -Description 'Disposable OCF paired Windows setup QA'
    $sid = $user.SID
    $users = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
    if (!(Get-LocalGroupMember -SID $users | Where-Object SID -eq $sid)) {
        Add-LocalGroupMember -SID $users -Member $user
    }
    $acl = Get-Acl -LiteralPath $root
    $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
        $sid, 'ReadAndExecute', 'ContainerInherit,ObjectInherit', 'None', 'Allow'))
    Set-Acl -LiteralPath $root -AclObject $acl
    $cred = [PSCredential]::new("$env:COMPUTERNAME\$name", $secret)
    $stdout = Join-Path $root 'probe.log'
    $stderr = Join-Path $root 'probe.err'
    $argsLine = '-NoLogo -NoProfile -NonInteractive -STA -File "{0}\probe.ps1" -ExpectedSid {1}' -f $root,$sid.Value
    $worker = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList $argsLine -Credential $cred -LoadUserProfile -UseNewEnvironment -WorkingDirectory $root -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    if (!$worker.WaitForExit(600000)) { throw 'Paired setup test timed out.' }
    Get-Content -LiteralPath $stdout | Write-Output
    if ($worker.ExitCode -ne 0) { Get-Content -LiteralPath $stderr | Write-Output; throw 'Paired setup test failed.' }
    $profile = Get-CimInstance Win32_UserProfile -Filter "SID = '$($sid.Value)'"
    $pic = Join-Path $profile.LocalPath 'AppData\Local\ocf-paired-settings.png'
    if (Test-Path -LiteralPath $pic -PathType Leaf) {
        $null = New-Item -ItemType Directory -Path $Evidence -Force
        Copy-Item -LiteralPath $pic -Destination (Join-Path $Evidence 'windows-setup-updates-settings.png')
    }
} finally {
    try {
        if ($worker -and !$worker.HasExited) { Stop-Process -Id $worker.Id -Force }
        if ($user) {
            $sid = $user.SID.Value
            try {
                $owned = Get-CimInstance Win32_Process -Filter "Name = 'ocf_preview.exe'"
                foreach ($proc in $owned) {
                    $owner = Invoke-CimMethod -InputObject $proc -MethodName GetOwnerSid
                    if ($owner.ReturnValue -eq 0 -and $owner.Sid -ceq $sid) {
                        Stop-Process -Id $proc.ProcessId -Force
                    }
                }
                $until = [DateTime]::UtcNow.AddSeconds(12)
                do {
                    $profile = Get-CimInstance Win32_UserProfile -Filter "SID = '$sid'"
                    if (!$profile -or !$profile.Loaded) { break }
                    Start-Sleep -Milliseconds 350
                } until ([DateTime]::UtcNow -ge $until)
                if ($profile -and !$profile.Special) {
                    if ($profile.Loaded) { throw 'Temporary profile still loaded; hosted VM will be discarded.' }
                    $profile | Remove-CimInstance
                }
            } finally { Remove-LocalUser -SID $user.SID }
        }
    } finally {
        if ($secret) { $secret.Dispose() }
        if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
    }
}
