# SPDX-License-Identifier: Apache-2.0
# Runs inside the disposable Windows standard user's own loaded profile.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ExpectedSid,
    [Parameter(Mandatory)][string]$ProgramPath,
    [Parameter(Mandatory)][ValidateSet('en-US', 'es-MX', 'pt-BR')][string]$Locale,
    [switch]$ConfigureOnly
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
if ($ConfigureOnly) {
    # This prepares only the temporary Windows account's own language list.
    # The host creates a separate genuine logon before launching the app.
    Set-WinUserLanguageList -LanguageList (New-WinUserLanguageList $Locale) -Force
}
$preferred = (Get-WinUserLanguageList | Select-Object -First 1).LanguageTag
if ($preferred -cne $Locale) { throw "Windows profile did not select $Locale." }
if ($ConfigureOnly) { return }

Add-Type -AssemblyName 'Accessibility'
Add-Type -Path (Join-Path $PSScriptRoot 'windows-portable-standard-accessibility.cs') -ReferencedAssemblies ([Accessibility.IAccessible].Assembly.Location)
$nativeLanguage = [OcfWindowsAccessibility]::ReadNativeFirstLanguage()
if ($nativeLanguage -cmatch '^[A-Za-z0-9-]{2,20}$') {
    Write-Output "Windows thread preferred UI language for requested ${Locale}: $nativeLanguage."
} else {
    Write-Output "Windows thread preferred UI language could not be read for $Locale."
}
function Test-Locale ([string]$Tag, [string]$HomeName, [string]$SettingsName) {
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
        do {
            $app.Refresh()
            $names = [OcfWindowsAccessibility]::ReadNames(
                $app.MainWindowHandle, [uint32]$app.Id, $HomeName, $SettingsName
            )
            if ($names -eq 3) {
                Write-Output "Verified real Home and Settings labels from the $Tag Windows preference."
                return
            }
            Start-Sleep -Milliseconds 400
        } until ([DateTime]::UtcNow -ge $deadline)
        Write-Output "MSAA label observations for ${Tag}: Home=$([bool]($names -band 1)); Settings=$([bool]($names -band 2))."
        if ($Tag -cne 'en-US') {
            $fallback = [OcfWindowsAccessibility]::ReadNames(
                $app.MainWindowHandle, [uint32]$app.Id, 'Listen', 'Settings'
            )
            Write-Output "MSAA English fallback observations for ${Tag}: Home=$([bool]($fallback -band 1)); Settings=$([bool]($fallback -band 2))."
        }
        throw "Mounted accessibility evidence did not verify localized Home and Settings labels for $Tag."
    } finally {
        if ($app -and !$app.HasExited) {
            $null = $app.CloseMainWindow()
            if (!$app.WaitForExit(5000)) { Stop-Process -Id $app.Id -Force }
        }
    }
}

switch ($Locale) {
    'en-US' { Test-Locale $Locale 'Listen' 'Settings' }
    'es-MX' { Test-Locale $Locale 'Escuchar' 'Ajustes' }
    'pt-BR' { Test-Locale $Locale 'Ouvir' "Configura$([char]0xE7)$([char]0xF5)es" }
}
