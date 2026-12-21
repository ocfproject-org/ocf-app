# SPDX-License-Identifier: Apache-2.0
# Runs inside the disposable Windows standard user's own loaded profile.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ExpectedSid,
    [Parameter(Mandatory)][string]$ProgramPath
)
$ErrorActionPreference = 'Stop'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [Security.Principal.WindowsPrincipal]::new($identity)
if ($identity.User.Value -cne $ExpectedSid -or
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Standard user token was not proven before launch.'
}
$tokenGroups = @($identity.Groups | ForEach-Object Value)
if ($tokenGroups -contains 'S-1-5-32-544') {
    throw 'Administrators group is in the token, including deny-only membership.'
}
$groups = & "$env:SystemRoot/System32/whoami.exe" /groups /fo csv /nh
if ($LASTEXITCODE -ne 0 -or -not ($groups | Select-String -SimpleMatch 'S-1-16-8192') -or
    ($groups | Select-String -SimpleMatch 'S-1-16-12288')) {
    throw 'The standard user token must have medium integrity, not high.'
}
$profile = [Environment]::GetFolderPath('UserProfile')
$local = [Environment]::GetFolderPath('LocalApplicationData')
$roaming = [Environment]::GetFolderPath('ApplicationData')
if (-not $identity.IsAuthenticated -or -not $profile -or
    -not $local.StartsWith("$profile\", [StringComparison]::OrdinalIgnoreCase) -or
    -not $roaming.StartsWith("$profile\", [StringComparison]::OrdinalIgnoreCase)) {
    throw 'The disposable Windows user did not load a normal profile.'
}
$env:USERPROFILE = $profile
$env:LOCALAPPDATA = $local
$env:APPDATA = $roaming
Write-Output 'Confirmed an authenticated non-administrator Windows account with medium integrity.'
Add-Type -AssemblyName 'UIAutomationClient', 'UIAutomationTypes'

function Test-Locale ([string]$Tag, [string]$HomeName, [string]$SettingsName) {
    # Only the temporary account's own Windows language list is modified.
    Set-WinUserLanguageList -LanguageList (New-WinUserLanguageList $Tag) -Force
    $preferred = (Get-WinUserLanguageList | Select-Object -First 1).LanguageTag
    if ($preferred -cne $Tag) { throw "Windows profile did not select $Tag." }
    $app = $null
    try {
        $app = Start-Process -PassThru -FilePath $ProgramPath -WorkingDirectory (Split-Path -Parent $ProgramPath)
        $deadline = [DateTime]::UtcNow.AddSeconds(35)
        do {
            Start-Sleep -Milliseconds 400
            $app.Refresh()
        } until ($app.HasExited -or ($app.MainWindowHandle -ne 0 -and $app.MainWindowTitle -ceq 'OCF Preview') -or
            [DateTime]::UtcNow -ge $deadline)
        if ($app.HasExited -or $app.MainWindowHandle -eq 0 -or $app.MainWindowTitle -cne 'OCF Preview') {
            throw "The exact extracted ZIP did not open its Preview window for verified $Tag profile."
        }
        $nativeProcess = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $($app.Id)"
        $owner = Invoke-CimMethod -InputObject $nativeProcess -MethodName GetOwnerSid
        if ($owner.ReturnValue -ne 0 -or $owner.Sid -cne $ExpectedSid) {
            throw 'The opened app window is not owned by the proven disposable standard account.'
        }
        Write-Output "Observed actual OCF Preview window under the non-elevated $Tag profile."

        $deadline = [DateTime]::UtcNow.AddSeconds(15)
        $window = [System.Windows.Automation.AutomationElement]::FromHandle($app.MainWindowHandle)
        function NamedControl ([string]$Name) {
            $condition = [System.Windows.Automation.PropertyCondition]::new(
                [System.Windows.Automation.AutomationElement]::NameProperty, $Name
            )
            return $null -ne $window.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
        }
        do {
            if ((NamedControl $HomeName) -and (NamedControl $SettingsName)) {
                Write-Output "Verified real Home and Settings labels from the $Tag Windows preference."
                return
            }
            Start-Sleep -Milliseconds 400
        } until ([DateTime]::UtcNow -ge $deadline)
        throw "Mounted accessibility evidence did not verify localized Home and Settings labels for $Tag."
    } finally {
        if ($app -and !$app.HasExited) {
            $null = $app.CloseMainWindow()
            if (!$app.WaitForExit(5000)) { Stop-Process -Id $app.Id -Force }
        }
    }
}

Test-Locale 'en-US' 'Listen' 'Settings'
Test-Locale 'es-MX' 'Escuchar' 'Ajustes'
Test-Locale 'pt-BR' 'Ouvir' "Configura$([char]0xE7)$([char]0xF5)es"
