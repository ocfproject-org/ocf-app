# SPDX-License-Identifier: Apache-2.0
# Only a disposable hosted standard account, using the exact verified ZIP.
#Requires -Version 5.1
param([Parameter(Mandatory)][string]$ExpectedSid)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if ($identity.User.Value -cne $ExpectedSid -or
    $identity.Groups.Value -contains 'S-1-5-32-544' -or
    !((whoami /groups /fo csv /nh) -match 'S-1-16-8192')) {
    throw 'Genuine medium-integrity standard account required.'
}
$local = [Environment]::GetFolderPath('LocalApplicationData')
if (!$local -or !$local.StartsWith($env:USERPROFILE + '\',[StringComparison]::OrdinalIgnoreCase)) {
    throw 'Normal dedicated profile unavailable.'
}
$env:LOCALAPPDATA = $local
$root = Join-Path $local 'OCF locale rehearsal'
$install = Join-Path $local 'Programs\OCF'
if ((Test-Path $root) -or (Test-Path $install) -or (Test-Path (Join-Path $local 'OCF Preview'))) {
    throw 'Unexpected existing test state; refusing to touch it.'
}
$null = New-Item -ItemType Directory -Path $root
$zip = Join-Path $PSScriptRoot 'candidate.zip'
if ((Get-FileHash -LiteralPath $zip).Hash.ToLowerInvariant() -cne '3b4cb38ad6c9ae3e64c6ef2e68b384e6ebbbb391d218fc0df3fa46a18489eae8') {
    throw 'Exact ZIP changed after host verification.'
}
$portable = Join-Path $root 'portable'
$corrupt = Join-Path $root 'corrupt'
Expand-Archive -LiteralPath $zip -DestinationPath $portable
Expand-Archive -LiteralPath $zip -DestinationPath $corrupt
$asset = 'data\flutter_assets\assets\practice\affirmations-es.json'
$intactAsset = Join-Path $portable $asset
$corruptAsset = Join-Path $corrupt $asset
$originalHash = (Get-FileHash -LiteralPath $intactAsset).Hash
if ((Get-FileHash -LiteralPath $corruptAsset).Hash -cne $originalHash) { throw 'Fixture is not a byte copy.' }
[IO.File]::AppendAllText($corruptAsset, "`n", [Text.UTF8Encoding]::new($false))
if ((Get-FileHash -LiteralPath $corruptAsset).Hash -ceq $originalHash) { throw 'Corruption did not change bytes.' }
Add-Type -AssemblyName Accessibility
Add-Type -Path (Join-Path $PSScriptRoot 'accessibility.cs') -ReferencedAssemblies ([Accessibility.IAccessible].Assembly.Location)
$spanish = "Espa$([char]0xF1)ol (provisional)"
$portuguese = "Portugu$([char]0xEA)s (Brasil, provis$([char]0xF3)rio)"
$esLanguage = "Idioma de la aplicaci$([char]0xF3)n"
$ptLanguage = 'Idioma do aplicativo'
$ptSettings = "Configura$([char]0xE7)$([char]0xF5)es"
$exe = Join-Path $portable 'ocf_preview.exe'
$exeHash = (Get-FileHash -LiteralPath $exe).Hash
function Open-Owned([string]$Path) {
    if ((Get-FileHash -LiteralPath $Path).Hash -cne $exeHash) { throw 'Wrong executable.' }
    if ([Diagnostics.FileVersionInfo]::GetVersionInfo($Path).ProductVersion -cne '0.1.0-alpha.279+279') { throw 'Wrong version.' }
    $app = Start-Process -FilePath $Path -WorkingDirectory (Split-Path -Parent $Path) -PassThru
    $until = [DateTime]::UtcNow.AddSeconds(35)
    do {
        Start-Sleep -Milliseconds 300; $app.Refresh()
    } until ($app.HasExited -or $app.MainWindowHandle -ne 0 -or [DateTime]::UtcNow -ge $until)
    if ($app.HasExited -or $app.MainWindowHandle -eq 0 -or $app.MainWindowTitle -cne 'OCF Preview') { throw 'Exact app window unavailable.' }
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId = $($app.Id)"
    $owner = Invoke-CimMethod -InputObject $proc -MethodName GetOwnerSid
    if ($owner.ReturnValue -ne 0 -or $owner.Sid -cne $ExpectedSid) { throw 'Wrong app owner.' }
    $app
}
function Close-Owned($App) {
    if (!$App -or $App.HasExited) { return }
    $null = $App.CloseMainWindow()
    if (!$App.WaitForExit(12000)) { throw 'Normal close did not complete.' }
}
function Wait-Text($App,[string]$Caption) {
    $until = [DateTime]::UtcNow.AddSeconds(20)
    do {
        $App.Refresh()
        if (!$App.HasExited -and [OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,$Caption)) { return }
        Start-Sleep -Milliseconds 220
    } until ([DateTime]::UtcNow -ge $until)
    throw "Actual owned app text unavailable: $Caption"
}
function Invoke-Named($App,[string[]]$Names,[switch]$Menu) {
    $App.Refresh()
    if (![OcfWindowsAccessibility]::RequestForeground($App.MainWindowHandle,[uint32]$App.Id)) { throw 'Cannot activate exact owned window.' }
    # Try normal owned accessibility default action, then verified focus only.
    foreach ($name in $Names) {
        if ([OcfWindowsAccessibility]::Activate($App.MainWindowHandle,[uint32]$App.Id,$name)) {
            Start-Sleep -Milliseconds 450
            return
        }
    }
    $limit = if ($Menu) { 12 } else { 48 }
    for ($step=0; $step -lt $limit; $step++) {
        foreach ($name in $Names) {
            if ([OcfWindowsAccessibility]::EnterIfFocused($App.MainWindowHandle,[uint32]$App.Id,$name)) {
                Start-Sleep -Milliseconds 450
                return
            }
        }
        if (![OcfWindowsAccessibility]::AdvanceFocus($App.MainWindowHandle,[uint32]$App.Id,[bool]$Menu,($Menu -and $step -ge 6))) {
            throw 'Lost verified own-window focus.'
        }
        Start-Sleep -Milliseconds 180
    }
    throw "Exact control unavailable: $($Names -join ' / ')"
}
function Confirm-Locale($App,[string]$HomeCaption,[string]$Settings) {
    Wait-Text $App $HomeCaption
    Wait-Text $App $Settings
}
function Choose-Language($App,[string]$Nav,[string[]]$Picker,[string]$Option,[string]$HomeCaption,[string]$Settings) {
    Invoke-Named $App @($Nav)
    Wait-Text $App $Picker[0]
    Invoke-Named $App $Picker
    Wait-Text $App $Option
    Invoke-Named $App @($Option) -Menu
    Confirm-Locale $App $HomeCaption $Settings
    Write-Output "Actual Settings selection confirmed: $HomeCaption / $Settings."
}
function Verify-Intact([string]$Path,[string]$Label) {
    $app = $null
    try {
        $app = Open-Owned $Path
        Confirm-Locale $app 'Listen' 'Settings'
        Choose-Language $app 'Settings' @('App language','Follow device','English') $spanish 'Escuchar' 'Ajustes'
        Close-Owned $app; $app = $null
        $app = Open-Owned $Path
        Confirm-Locale $app 'Escuchar' 'Ajustes'
        Choose-Language $app 'Ajustes' @($esLanguage,$spanish) $portuguese 'Ouvir' $ptSettings
        Close-Owned $app; $app = $null
        $app = Open-Owned $Path
        Confirm-Locale $app 'Ouvir' $ptSettings
        Write-Output "$Label verified actual ES/PT-BR Settings and cold process persistence."
    } finally { Close-Owned $app }
}
$app = $null
try {
    Verify-Intact $exe 'Portable ZIP'
    # Retain the temporary account's PT-BR choice, then launch exact copied AOT
    # with one deliberately corrupted localized asset. Must fall back to EN.
    $app = Open-Owned (Join-Path $corrupt 'ocf_preview.exe')
    Confirm-Locale $app 'Listen' 'Settings'
    Invoke-Named $app @('Settings')
    Wait-Text $app 'App language'
    Wait-Text $app 'Changes the app'
    if ([OcfWindowsAccessibility]::ContainsOwnedText($app.MainWindowHandle,[uint32]$app.Id,'Spanish and Brazilian Portuguese include provisional')) { throw 'Corrupt pack admitted.' }
    Invoke-Named $app @('App language','Follow device','English')
    Wait-Text $app 'English'
    foreach ($option in @($spanish,$portuguese,"Espa$([char]0xF1)ol","Portugu$([char]0xEA)s")) {
        if ([OcfWindowsAccessibility]::ContainsOwnedText($app.MainWindowHandle,[uint32]$app.Id,$option)) { throw 'Corrupt pack offers a non-English locale.' }
    }
    Invoke-Named $app @('English') -Menu
    Confirm-Locale $app 'Listen' 'Settings'
    Close-Owned $app; $app = $null
    Write-Output 'Corrupt pack failed closed to English even with prior PT-BR choice.'
    # Test the exact public per-user Setup, whose installed bytes must match the portable ZIP.
    if ((Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'candidate.exe')).Hash.ToLowerInvariant() -cne 'e144dae989ee03a3bbd6d9865b0b9bf7b2be1ba44aa5473cb2aa4a25e1ea5f1f') { throw 'Exact Setup changed after host verification.' }
    $setup = Start-Process -FilePath (Join-Path $PSScriptRoot 'candidate.exe') -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -PassThru
    if (!$setup.WaitForExit(45000) -or $setup.ExitCode -ne 0) { throw 'Disposable standard-user Setup failed.' }
    $installed = Join-Path $install 'ocf_preview.exe'
    if ((Get-FileHash -LiteralPath $installed).Hash -cne $exeHash -or
        (Get-FileHash -LiteralPath (Join-Path $install $asset)).Hash -cne $originalHash) { throw 'Setup changed exact portable executable/locale bytes.' }
    Verify-Intact $installed 'Per-user Setup'
    $app = Open-Owned $installed
    Confirm-Locale $app 'Ouvir' $ptSettings
    Choose-Language $app $ptSettings @($ptLanguage,$portuguese) 'English' 'Listen' 'Settings'
    Close-Owned $app; $app = $null
    if ((Get-FileHash -LiteralPath $intactAsset).Hash -cne $originalHash) { throw 'Intact package changed.' }
    Write-Output 'Exact Windows portable and Setup native locale admission, persistence, cross-locale selection and corruption fallback passed.'
} finally { Close-Owned $app }
