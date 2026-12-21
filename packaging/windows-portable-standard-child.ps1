# SPDX-License-Identifier: Apache-2.0
# Runs inside the disposable Windows standard user's own loaded profile.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ExpectedSid,
    [Parameter(Mandatory)][string]$ProgramPath,
    [Parameter(Mandatory)][ValidateSet('en-US', 'es-MX', 'pt-BR')][string]$Locale,
    [switch]$ConfigureOnly,
    [switch]$VerifyPicker,
    [switch]$KeyboardPicker,
    [switch]$CatalogReader,
    [switch]$InfoReader,
    [switch]$SettingsReader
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
function Open-OwnedWindow {
    $app = Start-Process -PassThru -FilePath $ProgramPath -WorkingDirectory (Split-Path -Parent $ProgramPath)
    try {
        $deadline = [DateTime]::UtcNow.AddSeconds(35)
        do {
            Start-Sleep -Milliseconds 400
            $app.Refresh()
        } until ($app.HasExited -or ($app.MainWindowHandle -ne 0 -and $app.MainWindowTitle -ceq 'OCF Preview') -or
            [DateTime]::UtcNow -ge $deadline)
        if ($app.HasExited -or $app.MainWindowHandle -eq 0 -or $app.MainWindowTitle -cne 'OCF Preview') {
            throw "The exact extracted ZIP did not open its Preview window for verified $Locale profile."
        }
        $nativeProcess = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $($app.Id)"
        $owner = Invoke-CimMethod -InputObject $nativeProcess -MethodName GetOwnerSid
        if ($owner.ReturnValue -ne 0 -or $owner.Sid -cne $ExpectedSid) {
            throw 'The opened app window is not owned by the proven disposable standard account.'
        }
        return $app
    } catch {
        Close-OwnedWindow $app
        throw
    }
}

function Close-OwnedWindow ($App) {
    if ($App -and !$App.HasExited) {
        $null = $App.CloseMainWindow()
        if (!$App.WaitForExit(5000)) { Stop-Process -Id $App.Id -Force }
    }
}

function Read-Captions ($App, [string]$HomeCaption, [string]$SettingsCaption) {
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    do {
        $App.Refresh()
        $names = [OcfWindowsAccessibility]::ReadNames(
            $App.MainWindowHandle, [uint32]$App.Id, $HomeCaption, $SettingsCaption
        )
        if ($names -eq 3) { return $names }
        Start-Sleep -Milliseconds 400
    } until ([DateTime]::UtcNow -ge $deadline)
    return $names
}

function Invoke-Named ($App, [string[]]$Names, [string]$Phase) {
    if ($KeyboardPicker) {
        $App.Refresh()
        if (![OcfWindowsAccessibility]::RequestForeground($App.MainWindowHandle, [uint32]$App.Id)) {
            throw 'Keyboard probe could not activate the verified own OCF window; no input sent.'
        }
        $menu = $Phase.EndsWith(' option', [StringComparison]::Ordinal)
        for ($step = 0; $step -lt 48; $step++) {
            $App.Refresh()
            foreach ($name in $Names) {
                if ([OcfWindowsAccessibility]::EnterIfFocused($App.MainWindowHandle, [uint32]$App.Id, $name)) {
                    Write-Output "Verified exact keyboard focus and pressed Enter: $Phase."
                    return
                }
            }
            # Menu focus starts on the persisted selection. ArrowDown need not
            # wrap, so examine both directions from this bounded search.
            $up = $menu -and $step -ge 6
            if ($menu -and $step -ge 12) { break }
            if (![OcfWindowsAccessibility]::AdvanceFocus($App.MainWindowHandle, [uint32]$App.Id, $menu, $up)) {
                throw 'Keyboard probe lost verified own-window focus or Windows rejected input.'
            }
            Start-Sleep -Milliseconds 180
        }
        throw "Keyboard probe could not focus the exact required control: $Phase."
    }
    $deadline = [DateTime]::UtcNow.AddSeconds(12)
    do {
        $App.Refresh()
        foreach ($name in $Names) {
            if ([OcfWindowsAccessibility]::Activate($App.MainWindowHandle, [uint32]$App.Id, $name)) {
                return
            }
        }
        Start-Sleep -Milliseconds 380
    } until ([DateTime]::UtcNow -ge $deadline)
    throw "Normal Settings picker control was unavailable: $Phase."
}

function Test-Locale ([string]$Tag, [string]$HomeName, [string]$SettingsName) {
    $app = $null
    try {
        $app = Open-OwnedWindow
        Write-Output "Observed actual OCF Preview window under the non-elevated $Tag profile."
        $names = Read-Captions $app $HomeName $SettingsName
        if ($names -eq 3) {
            Write-Output "Verified real Home and Settings labels from the $Tag Windows preference."
            return
        }
        Write-Output "MSAA label observations for ${Tag}: Home=$([bool]($names -band 1)); Settings=$([bool]($names -band 2))."
        if ($Tag -cne 'en-US') {
            $fallback = [OcfWindowsAccessibility]::ReadNames(
                $app.MainWindowHandle, [uint32]$app.Id, 'Listen', 'Settings'
            )
            Write-Output "MSAA English fallback observations for ${Tag}: Home=$([bool]($fallback -band 1)); Settings=$([bool]($fallback -band 2))."
        }
        throw "Mounted accessibility evidence did not verify localized Home and Settings labels for $Tag."
    } finally { Close-OwnedWindow $app }
}

function Search-PackagedCatalog ($App, [string]$Caption, [string]$Term) {
    for ($step = 0; $step -lt 48; $step++) {
        $App.Refresh()
        if ([OcfWindowsAccessibility]::SearchIfFocused($App.MainWindowHandle, [uint32]$App.Id, $Caption, $Term)) {
            return
        }
        if (![OcfWindowsAccessibility]::AdvanceFocus($App.MainWindowHandle, [uint32]$App.Id, $false, $false)) {
            throw 'Packaged text route lost verified own-window focus.'
        }
        Start-Sleep -Milliseconds 180
    }
    throw 'Packaged text route could not focus the verified search field.'
}

function Require-PackagedCaption ($App, [string]$Text, [string]$Phase) {
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    do {
        $App.Refresh()
        if ([OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle, [uint32]$App.Id, $Text)) { return }
        Start-Sleep -Milliseconds 300
    } until ([DateTime]::UtcNow -ge $deadline)
    throw "Packaged text route could not verify $Phase."
}

function Verify-PackagedCatalog ($App, [string]$Tag) {
    $markers = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'windows-portable-catalog-markers.json') -Raw -Encoding UTF8 |
        ConvertFrom-Json
    $expected = $markers.PSObject.Properties[$Tag].Value
    if (!$expected) { throw 'Packaged text route has no reviewed marker set.' }
    # These actions are navigation/search and the bundled script reader only.
    # No playback, online transcript, refresh, download, or copy control.
    Invoke-Named $App @($expected.listen) "$Tag Listen tab"
    Invoke-Named $App @($expected.browse) "$Tag Browse official recordings"
    Search-PackagedCatalog $App $expected.search 'OCF-EXP-005'
    Require-PackagedCaption $App $expected.orderedCues "$Tag ordered Clear Zone cues"
    Write-Output "Verified visible $Tag Clear Zone cue order from the bundled catalog."
    # The normal Guide button opens the first-reader help. Its explicit Open
    # Preparation button selects standalone details through the official UI,
    # avoiding the compound search row with a separate trailing Play action.
    Invoke-Named $App @($expected.guide) "$Tag Function Guide"
    Invoke-Named $App @($expected.openPreparation) "$Tag Guide Open Preparation"
    Require-PackagedCaption $App $expected.preparation "$Tag standalone Preparation title"
    Invoke-Named $App @($expected.reader) "$Tag packaged Preparation reader"
    Require-PackagedCaption $App $expected.opening "$Tag Preparation opening"
    Write-Output "Verified visible $Tag standalone Preparation script from the packaged reader."
}

# Do not enable external links or invoke privacy/help actions inside these bundled pages.
function Verify-InfoRoutes ([string]$Tag, [string]$SettingsCaption) {
    $markers = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'windows-portable-catalog-markers.json') -Raw -Encoding UTF8 |
        ConvertFrom-Json
    $expected = $markers.PSObject.Properties[$Tag].Value.info
    if (!$expected) { throw 'Missing reviewed information route markers.' }
    $failures = @()
    foreach ($route in @('tour', 'help', 'changelog', 'privacy')) {
        $window = $null
        try {
            $window = Open-OwnedWindow
            Invoke-Named $window @($SettingsCaption) "$Tag Settings for $route" | Out-Host
            Require-PackagedCaption $window $expected.about "$Tag About heading"
            Invoke-Named $window @($expected.$route) "$Tag $route page" | Out-Host
            switch ($route) {
                'tour' {
                    Require-PackagedCaption $window $expected.tourTitle "$Tag Quick Tour title"
                    Require-PackagedCaption $window $expected.tourOpening "$Tag Quick Tour opening"
                }
                'help' { Require-PackagedCaption $window $expected.helpSearch "$Tag Help search" }
                'changelog' { Require-PackagedCaption $window $expected.latest "$Tag bundled changelog section" }
                'privacy' { Require-PackagedCaption $window $expected.privacyWebsite "$Tag bundled privacy view" }
            }
            Write-Host "Observed bundled information route: $Tag $route."
        } catch {
            $failures += $route
            Write-Warning "Unverified bundled information route: $Tag $route."
        } finally { Close-OwnedWindow $window }
    }
    return [string]::Join(',', $failures)
}

function Read-ProbePreference ([string]$Name) {
    $path = Join-Path $env:LOCALAPPDATA "OCF Preview\$Name"
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { return 'absent' }
    $item = Get-Item -LiteralPath $path
    if ($item.Length -gt 16 -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Unexpected temporary-profile preference file.'
    }
    $value = (Get-Content -LiteralPath $path -Raw -Encoding UTF8).Trim()
    if ($value -cnotin @('system','light','dark','flac','mp3')) {
        throw 'Unexpected temporary-profile preference value.'
    }
    return $value
}

function Require-ProbePreference ([string]$FileName, [string]$Expected) {
    $deadline = [DateTime]::UtcNow.AddSeconds(5)
    do {
        if ((Read-ProbePreference $FileName) -ceq $Expected) { return }
        Start-Sleep -Milliseconds 130
    } until ([DateTime]::UtcNow -ge $deadline)
    throw 'Preference did not preserve the expected on-disk value.'
}

function Verify-SettingsMenus ($App, [string]$Tag, [string]$SettingsCaption, [string]$Family, [switch]$Cancelled) {
    $markers = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'windows-portable-catalog-markers.json') -Raw -Encoding UTF8 |
        ConvertFrom-Json
    $expected = $markers.PSObject.Properties[$Tag].Value.settings
    Invoke-Named $App @($SettingsCaption) "$Tag Settings tab"
    Require-PackagedCaption $App $expected.appearance "$Tag Appearance heading"
    Require-PackagedCaption $App $expected.settingsCopyFormatTitle "$Tag Format heading"
    $wantedTheme = if ($Tag -ceq 'es') { 'light' } else { 'dark' }
    $wantedFormat = if ($Tag -ceq 'es') { 'flac' } else { 'mp3' }
    foreach ($case in @(
        [pscustomobject]@{Name='theme'; Label=$expected.appTheme; File='appearance-v1.txt'; IsTheme=$true;
            Choices=@($expected.systemTheme,$expected.lightTheme,$expected.darkTheme); Wanted=$wantedTheme;
            WantedText=$(if ($wantedTheme -ceq 'light') { $expected.lightTheme } else { $expected.darkTheme });
            Alternate=$expected.systemTheme},
        [pscustomobject]@{Name='format'; Label=$expected.settingsCopyPreferredFormat; File='official-audio-format-v1.txt'; IsTheme=$false;
            Choices=@('FLAC','MP3'); Wanted=$wantedFormat; WantedText=$wantedFormat.ToUpperInvariant();
            Alternate=$(if ($wantedFormat -ceq 'mp3') { 'FLAC' } else { 'MP3' })}
    )) {
        if ($case.Name -cne $Family) { continue }
        $before = Read-ProbePreference $case.File
        if ($Cancelled) {
            if ($before -cne $case.Wanted) { throw 'Fresh process did not retain the previously chosen preference.' }
            Require-PackagedCaption $App $case.WantedText "$Tag retained $($case.Name) selection"
        }
        $default = if ($case.IsTheme) { $expected.systemTheme } else { 'FLAC' }
        $selected = switch ($before) {
            'dark' { $expected.darkTheme }; 'light' { $expected.lightTheme }
            'mp3' { 'MP3' }; default { $default }
        }
        Invoke-Named $App @($case.Label,$selected) "$Tag $($case.Name) dropdown"
        foreach ($choice in $case.Choices) {
            Require-PackagedCaption $App $choice "$Tag $($case.Name) option label"
        }
        if ($Cancelled) {
            $App.Refresh()
            if (![OcfWindowsAccessibility]::DismissOwnedMenu($App.MainWindowHandle, [uint32]$App.Id, $case.Alternate)) {
                throw 'Owned preference menu could not be dismissed, no unverified input sent.'
            }
            Start-Sleep -Milliseconds 450
            Require-ProbePreference $case.File $before
            Write-Host "Verified $Tag $($case.Name) options and dismissal without changing the saved choice after restart."
        } else {
            Invoke-Named $App @($case.WantedText) "$Tag $($case.Name) option"
            Require-ProbePreference $case.File $case.Wanted
            Write-Host "Verified $Tag $($case.Name) options and saved selection."
        }
    }
}

# Choosing a new theme rebuilds Flutter's themed controls and focus tree.
# Start each independent family/phase with a new, normally loaded owned window
# instead of carrying focus across a theme change or across an Escape.
function Verify-SettingsPair ([string]$Tag, [string]$SettingsCaption) {
    $missing = [Collections.Generic.List[string]]::new()
    foreach ($family in @('theme', 'format')) {
        foreach ($pass in @('choose', 'dismiss')) {
            $window = $null
            try {
                $window = Open-OwnedWindow
                Verify-SettingsMenus $window $Tag $SettingsCaption $family -Cancelled:($pass -ceq 'dismiss') | Out-Host
            } catch {
                $errorText = $_.Exception.Message
                $reason = 'unclassified-probe-error'
                switch -Regex ($errorText) {
                    '^Keyboard probe could not focus.*dropdown[.]$' { $reason = 'dropdown-focus-not-reached'; break }
                    '^Keyboard probe could not focus.*option[.]$' { $reason = 'option-focus-not-reached'; break }
                    '^Keyboard probe could not focus.*Settings tab[.]$' { $reason = 'settings-tab-focus-not-reached'; break }
                    '^Keyboard probe lost verified own-window focus' { $reason = 'foreground-input-rejected'; break }
                    '^Keyboard probe could not activate the verified own' { $reason = 'foreground-unavailable'; break }
                    '^Packaged text route could not verify' { $reason = 'expected-caption-not-seen'; break }
                    '^Owned preference menu could not be dismissed' { $reason = 'escape-not-sent'; break }
                    '^Fresh process did not retain' { $reason = 'persisted-value-mismatch'; break }
                    '^Preference did not preserve' { $reason = 'preference-value-mismatch'; break }
                    '^Unexpected temporary-profile preference' { $reason = 'preference-file-invalid'; break }
                    '^The exact extracted ZIP did not open' { $reason = 'startup-not-observed'; break }
                }
                Write-Warning "Settings sample $Tag $family $pass failed: $reason."
                $missing.Add("$Tag/$family/$pass")
                if ($pass -ceq 'choose') { break }
            } finally { Close-OwnedWindow $window }
        }
    }
    return [string]::Join(',', $missing)
}

function Verify-Picker {
    if ($Locale -cne 'en-US') { throw 'Picker smoke expects the separate English OS profile input.' }
    # OS is kept at English throughout. All language changes use the real app
    # Settings tab, dropdown, and options via their default accessibility action.
    $app = $null
    try {
        $app = Open-OwnedWindow
        if ((Read-Captions $app 'Listen' 'Settings') -ne 3) {
            throw 'Normal Settings picker control was unavailable: English baseline.'
        }
        $spanishName = "Espa$([char]0xF1)ol"
        $portugueseName = "Portugu$([char]0xEA)s (Brasil)"
        $ptSettings = "Configura$([char]0xE7)$([char]0xF5)es"
        $catalogFailures = @()
        $infoFailures = @()
        $settingsFailures = @()
        if ($SettingsReader) {
            Close-OwnedWindow $app
            $app = $null
            $result = Verify-SettingsPair 'en' 'Settings'
            if ($result) { $settingsFailures += $result }
            $app = Open-OwnedWindow
        }
        if ($InfoReader) {
            Close-OwnedWindow $app
            $app = $null
            if (Verify-InfoRoutes 'en' 'Settings') { $infoFailures += 'en' }
            $app = Open-OwnedWindow
        }
        foreach ($target in @(
            [pscustomobject]@{Tag='es'; Nav='Settings'; Picker=@('App language','Follow device','English');
                Option=$spanishName; Home='Escuchar'; Settings='Ajustes'},
            [pscustomobject]@{Tag='pt-BR'; Nav='Ajustes'; Picker=@("Idioma de la aplicaci$([char]0xF3)n",$spanishName);
                Option=$portugueseName; Home='Ouvir'; Settings=$ptSettings}
        )) {
            Invoke-Named $app @($target.Nav) "$($target.Tag) Settings tab"
            Invoke-Named $app $target.Picker "$($target.Tag) language dropdown"
            Invoke-Named $app @($target.Option) "$($target.Tag) language option"
            if ((Read-Captions $app $target.Home $target.Settings) -ne 3) {
                throw "Normal Settings picker did not render $($target.Tag) captions."
            }
            Write-Output "Verified real Settings picker switched mounted captions to $($target.Tag)."
            if ($SettingsReader) {
                Close-OwnedWindow $app
                $app = $null
                $result = Verify-SettingsPair $target.Tag $target.Settings
                if ($result) { $settingsFailures += $result }
                if ($target.Tag -ceq 'pt-BR') {
                    if ($settingsFailures.Count) {
                        throw 'One or more Settings family phases were unverified; see fixed phase warnings.'
                    }
                    return
                }
                $app = Open-OwnedWindow
                continue
            }
            if ($InfoReader) {
                Close-OwnedWindow $app
                $app = $null
                if (Verify-InfoRoutes $target.Tag $target.Settings) { $infoFailures += $target.Tag }
                if ($target.Tag -ceq 'pt-BR') {
                    if ($infoFailures.Count) { throw 'One or more bundled information routes were unverified.' }
                    return
                }
                $app = Open-OwnedWindow
                continue
            }
            if ($CatalogReader) {
                try {
                    Verify-PackagedCatalog $app $target.Tag
                } catch {
                    $catalogFailures += $target.Tag
                    # Fixed phase-only errors from the controller are safe;
                    # never emit general exceptions or raw window content.
                    $failure = $_.Exception.Message
                    if ($failure -cmatch '^(Keyboard probe could not focus the exact required control|Packaged text route could not verify):? [a-zA-Z0-9 -]+[.]$') {
                        Write-Warning $failure
                    } else {
                        Write-Warning "Packaged text route could not complete for $($target.Tag)."
                    }
                }
                if ($target.Tag -ceq 'pt-BR') {
                    if ($catalogFailures.Count) {
                        throw "Unverified packaged route cases: $($catalogFailures -join ', ')."
                    }
                    return
                }
            }
            Close-OwnedWindow $app
            $app = $null
            $app = Open-OwnedWindow
            if (!$CatalogReader) {
                if ((Read-Captions $app $target.Home $target.Settings) -ne 3) {
                    throw "Normal process restart did not preserve $($target.Tag) captions."
                }
                Write-Output "Verified a fresh OCF process retained $($target.Tag) Settings selection against English Windows."
            }
        }
    } finally { Close-OwnedWindow $app }
}

if ($VerifyPicker) {
    Verify-Picker
} else {
    switch ($Locale) {
        'en-US' { Test-Locale $Locale 'Listen' 'Settings' }
        'es-MX' { Test-Locale $Locale 'Escuchar' 'Ajustes' }
        'pt-BR' { Test-Locale $Locale 'Ouvir' "Configura$([char]0xE7)$([char]0xF5)es" }
    }
}
