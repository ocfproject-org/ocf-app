# SPDX-License-Identifier: Apache-2.0
# Only a disposable hosted standard account; public release bytes are pinned and rechecked.
#Requires -Version 5.1
param([Parameter(Mandatory)][string]$ExpectedSid,[Parameter(Mandatory)][ValidateSet('upgrade-locale','copy-handoff')][string]$Mode)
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
$data=Join-Path $local 'OCF Preview'
$exe=Join-Path $install 'ocf_preview.exe'
$marker=Join-Path $install 'ocf-install-channel.json'
$setupStaging=Join-Path $local 'OCF Setup Staging'
if(Test-Path -LiteralPath $setupStaging){throw 'Unexpected existing staging tree.'}
$baselineVersion='0.1.0-alpha.279+279'
$candidateVersion='0.1.0-alpha.283+283'
$setupSha='242dab8a70d7157e420660eebe14afd6f2343183304ad8aea3a5ef1d823ccac3'
$pins=@{
    'baseline.zip'='3b4cb38ad6c9ae3e64c6ef2e68b384e6ebbbb391d218fc0df3fa46a18489eae8'
    'baseline.exe'='e144dae989ee03a3bbd6d9865b0b9bf7b2be1ba44aa5473cb2aa4a25e1ea5f1f'
    'candidate.zip'='d70d05620daa6c0c71f62f3d823afbc068fc760c0620759377b04aab1b722e58'
    'candidate.exe'=$setupSha
}
foreach($file in $pins.Keys){
    if((Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $file)).Hash.ToLowerInvariant() -cne $pins[$file]){throw 'Public artifact changed after host verification.'}
}
Write-Output "Verified genuine standard account and all four exact public installer/ZIP hashes; mode $Mode."
$baseline=Join-Path $root 'baseline-portable'
$portable=Join-Path $root 'candidate-portable'
Expand-Archive -LiteralPath (Join-Path $PSScriptRoot 'baseline.zip') -DestinationPath $baseline
Expand-Archive -LiteralPath (Join-Path $PSScriptRoot 'candidate.zip') -DestinationPath $portable
$baselineExeHash=(Get-FileHash -LiteralPath (Join-Path $baseline 'ocf_preview.exe')).Hash
$candidateExeHash=(Get-FileHash -LiteralPath (Join-Path $portable 'ocf_preview.exe')).Hash
Add-Type -AssemblyName Accessibility
Add-Type -Path (Join-Path $PSScriptRoot 'accessibility.cs') -ReferencedAssemblies ([Accessibility.IAccessible].Assembly.Location)
$spanish = "Espa$([char]0xF1)ol (provisional)"
$portuguese = "Portugu$([char]0xEA)s (Brasil, provis$([char]0xF3)rio)"
$esLanguage = "Idioma de la aplicaci$([char]0xF3)n"
$ptLanguage = 'Idioma do aplicativo'
$ptSettings = "Configura$([char]0xE7)$([char]0xF5)es"
function Open-Owned([string]$Path,[string]$ExpectedHash,[string]$ExpectedVersion) {
    if ((Get-FileHash -LiteralPath $Path).Hash -cne $ExpectedHash) { throw 'Wrong executable.' }
    if ([Diagnostics.FileVersionInfo]::GetVersionInfo($Path).ProductVersion -cne $ExpectedVersion) { throw 'Wrong version.' }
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
function Wait-Text($App,[string]$Caption,[int]$Seconds=20) {
    $until = [DateTime]::UtcNow.AddSeconds($Seconds)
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

function Run-PublicSetup([string]$Name) {
    # Separate standalone release installation only. Never run or alter the
    # Internet-zone-marked file saved by the in-app updater. Windows policy stays in control.
    if($Name -cnotin @('baseline.exe','candidate.exe')){throw 'Not a pinned public host-download Setup.'}
    $path=Join-Path $PSScriptRoot $Name
    if((Get-FileHash -LiteralPath $path).Hash.ToLowerInvariant() -cne $pins[$Name]){throw 'Setup changed before launch.'}
    $setup=Start-Process -FilePath $path -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -PassThru
    if(!$setup.WaitForExit(45000) -or $setup.ExitCode -ne 0){throw 'Ordinary public Setup did not finish; no OS security warning bypass attempted.'}
}
function Verify-Payload([string]$Tree,[string]$Label){
    if((Get-Content -Raw -LiteralPath $marker) -cne '{"schema":1,"channel":"github-install","platform":"windows","scope":"user","app_id":"OCFProject.OCF.Windows.User"}'){
        throw 'Per-user installer channel marker mismatch.'
    }
    if(Test-Path -LiteralPath (Join-Path $Tree 'ocf-install-channel.json')){throw 'Portable ZIP incorrectly marked.'}
    $count=0
    foreach($file in Get-ChildItem -LiteralPath $Tree -Recurse -File){
        $relative=$file.FullName.Substring($Tree.Length+1)
        $installed=Join-Path $install $relative
        if((Get-FileHash -LiteralPath $installed).Hash -cne (Get-FileHash -LiteralPath $file.FullName).Hash){throw 'Installed public payload differs from exact portable ZIP.'}
        $count++
    }
    if($count -lt 30){throw 'Unexpected incomplete portable payload.'}
    Write-Output "${Label}: all $count exact portable payload files match installed bytes."
}
function Select-Languages([string]$Path,[string]$Hash,[string]$Version,[string]$Label){
    $a=$null
    try{
        $a=Open-Owned $Path $Hash $Version
        Confirm-Locale $a 'Listen' 'Settings'
        Choose-Language $a 'Settings' @('App language','Follow device','English') $spanish 'Escuchar' 'Ajustes'
        Close-Owned $a; $a=$null
        $a=Open-Owned $Path $Hash $Version
        Confirm-Locale $a 'Escuchar' 'Ajustes'
        Choose-Language $a 'Ajustes' @($esLanguage,$spanish) $portuguese 'Ouvir' $ptSettings
        Close-Owned $a; $a=$null
        $a=Open-Owned $Path $Hash $Version
        Confirm-Locale $a 'Ouvir' $ptSettings
        Write-Output "$Label actual ES/PT-BR Settings and cold persistence passed."
    }finally{Close-Owned $a}
}
function Invoke-VerifiedAction($App,[string]$Title,[int]$Steps=48){
    $App.Refresh()
    if(![OcfWindowsAccessibility]::RequestForeground($App.MainWindowHandle,[uint32]$App.Id)){throw 'Cannot activate exact owned app window.'}
    for($i=0;$i -lt $Steps;$i++){
        if([OcfWindowsAccessibility]::EnterIfFocused($App.MainWindowHandle,[uint32]$App.Id,$Title)){
            Write-Host "Activated exact focused app control: $Title."
            return
        }
        if(![OcfWindowsAccessibility]::AdvanceFocus($App.MainWindowHandle,[uint32]$App.Id,$false,$false)){throw 'Lost verified app-owned keyboard focus.'}
        Start-Sleep -Milliseconds 160
    }
    throw "Exact owned keyboard action unavailable: $Title"
}
function Probe-PublicInventory {
    # A failed UI check is never replaced by this diagnostic. The same disposable
    # standard account makes one additional unauthenticated read-only GET, so we
    # can distinguish hosted transport/rate limiting from app behavior. The
    # response stays in the disposable account, is never printed or fed to OCF.
    $body=Join-Path $root 'unauthenticated-public-inventory.json'
    $status=curl.exe --disable --max-time 20 --silent --show-error -H 'Accept: application/vnd.github+json' -A 'Dart/3.14 (dart:io)' --output $body --write-out '%{http_code} %{size_download}' 'https://api.github.com/repos/ocfproject-org/ocf-app/releases?per_page=10'
    Write-Host "Standard-account unauthenticated public inventory diagnostic: curl exit $LASTEXITCODE; HTTP status/bytes $status."
    try{
        if($status -notmatch '^200 [0-9]+$'){return}
        $rows=@(Get-Content -Raw -LiteralPath $body | ConvertFrom-Json)
        $release=@($rows | Where-Object tag_name -CEQ 'v0.1.0-alpha.283')
        $setup=@($release.assets | Where-Object name -CEQ 'ocf-preview_0.1.0-alpha.283_windows-x64-setup.exe')
        $sidecar=@($release.assets | Where-Object name -CEQ 'ocf-preview_0.1.0-alpha.283_windows-x64-setup.exe.sha256')
        Write-Host "Public inventory rows $($rows.Count), exact release rows $($release.Count), Setup rows $($setup.Count), sidecar rows $($sidecar.Count)."
    }catch{Write-Host 'Public inventory diagnostic could not parse JSON; raw response not logged.'}
}
function Wait-PublicOffer($App){
    $until=[DateTime]::UtcNow.AddSeconds(65)
    do{
        $App.Refresh()
        $owner=[uint32]$App.Id
        $window=$App.MainWindowHandle
        $errorVisible=[OcfWindowsAccessibility]::ContainsOwnedText($window,$owner,'Could not verify the Windows update')
        $noneVisible=[OcfWindowsAccessibility]::ContainsOwnedText($window,$owner,'No newer Windows setup is available.')
        if($errorVisible -or $noneVisible){
            Write-Host "Actual updater visible result: failure=$errorVisible; no-compatible-offer=$noneVisible."
            Probe-PublicInventory
            throw 'Actual public updater did not provide the pinned offer; visible app state retained.'
        }
        $versionVisible=[OcfWindowsAccessibility]::ContainsOwnedText($window,$owner,'0.1.0-alpha.283')
        $notesVisible=[OcfWindowsAccessibility]::ContainsOwnedText($window,$owner,'Restore translation feedback actions for the Function Guide index')
        $downloadVisible=[OcfWindowsAccessibility]::ContainsOwnedText($window,$owner,'Download setup')
        if($versionVisible -and $notesVisible -and $downloadVisible){return}
        Start-Sleep -Milliseconds 220
    }until([DateTime]::UtcNow -ge $until)
    $App.Refresh()
    Write-Host "Actual offer timeout: app-alive=$(!$App.HasExited); exact-version=$versionVisible; exact-notes=$notesVisible; Download=$downloadVisible."
    Probe-PublicInventory
    throw 'Actual owned app did not expose the exact public Alpha.283 release offer.'
}
function Verify-PublicCopy($App){
    Invoke-Named $App @('Settings')
    Wait-Text $App 'About OCF'
    Wait-Text $App 'Check for Windows updates'
    Invoke-VerifiedAction $App 'Check for Windows updates'
    Wait-PublicOffer $App
    Write-Host 'Actual public updater offered exact Alpha.283 and its published release note; no fixture HTTP.'
    Invoke-VerifiedAction $App 'Download setup'
    $until=[DateTime]::UtcNow.AddSeconds(270)
    do{
        $App.Refresh()
        if([OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'This installer is unsigned')){break}
        if([OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'Could not verify the Windows update')){throw 'Public release offer was visible but actual stage failed.'}
        Start-Sleep -Milliseconds 220
    }until([DateTime]::UtcNow -ge $until)
    Wait-Text $App 'This installer is unsigned' 1
    $staged=@(Get-ChildItem -LiteralPath $setupStaging -Recurse -File -Filter 'ocf-preview_0.1.0-alpha.283_windows-x64-setup.exe')
    if($staged.Count -ne 1 -or $staged[0].Length -ne 21351157 -or (Get-FileHash -LiteralPath $staged[0].FullName).Hash.ToLowerInvariant() -cne $setupSha){throw 'App-staged bytes do not match exact public .283.'}
    $stagePath=$staged[0].FullName
    $zone=Get-Content -LiteralPath $stagePath -Stream 'Zone.Identifier' -ErrorAction SilentlyContinue
    if($zone -notcontains 'ZoneId=3'){throw 'Internet ZoneId 3 not present; no policy alteration attempted.'}
    Write-Host 'Actual public .283 staged SHA-256, length and Internet ZoneId 3 verified.'
    Add-Type -AssemblyName System.Windows.Forms
    if([System.Threading.Thread]::CurrentThread.ApartmentState -ne 'STA'){throw 'Clipboard test requires standard-user STA.'}
    Invoke-VerifiedAction $App 'Copy installer path'
    Wait-Text $App 'Installer path copied.'
    $copied=$null; $until=[DateTime]::UtcNow.AddSeconds(8)
    do{
        try{$copied=[System.Windows.Forms.Clipboard]::GetText()}
        catch [System.Runtime.InteropServices.ExternalException]{$copied=$null}
        if($copied -ceq $stagePath){break}
        Start-Sleep -Milliseconds 160
    }until([DateTime]::UtcNow -ge $until)
    if($copied -cne $stagePath){throw 'Copied path did not equal the verified stage; clipboard content not logged.'}
    if([OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'Open Windows setup')){throw 'Direct Open still offered after manual path copy.'}
    Write-Host 'Actual public copy confirmation and exact clipboard path verified; direct Open no longer offered.'
    return $stagePath
}
$app=$null
try{
    Run-PublicSetup 'baseline.exe'
    Verify-Payload $baseline 'Alpha.279'
    if($Mode -ceq 'copy-handoff'){
        $app=Open-Owned $exe $baselineExeHash $baselineVersion
        Confirm-Locale $app 'Listen' 'Settings'
        $stage=Verify-PublicCopy $app
        Close-Owned $app; $app=$null
        if(!(Test-Path -LiteralPath $stage -PathType Leaf) -or (Get-FileHash -LiteralPath $stage).Hash.ToLowerInvariant() -cne $setupSha){throw 'Actual staged file missing/changed after normal close.'}
        if((Get-Content -LiteralPath $stage -Stream 'Zone.Identifier') -notcontains 'ZoneId=3'){throw 'Internet ZoneId 3 changed after normal close.'}
        if((Get-FileHash -LiteralPath $exe).Hash -cne $baselineExeHash){throw 'Baseline executable changed despite no install action.'}
        $app=Open-Owned $exe $baselineExeHash $baselineVersion
        Confirm-Locale $app 'Listen' 'Settings'
        Close-Owned $app; $app=$null
        Write-Output 'PUBLIC COPY HANDOFF PASSED: exact .283 bytes/ZoneId retained after normal close, .279 still relaunches. Deliberately did not launch Internet-zone staged Setup or interact with OS warning. This is not full in-app installation acceptance.'
        return
    }
    # Standalone upgrade and locale job intentionally uses a separate hosted
    # account from Copy mode; it does not remove, clone or execute app-staged bytes.
    Select-Languages $exe $baselineExeHash $baselineVersion 'Installed Alpha.279'
    $language=Join-Path $data 'app-language-v1.txt'
    if((Get-Content -Raw -LiteralPath $language).Trim() -cne 'brazilianPortuguese'){throw 'Expected actual stored Portuguese choice.'}
    $langHash=(Get-FileHash -LiteralPath $language).Hash
    $sentinel=Join-Path $data 'qa-public-upgrade-synthetic.txt'
    [IO.File]::WriteAllText($sentinel,'Synthetic disposable upgrade data')
    $sentinelHash=(Get-FileHash -LiteralPath $sentinel).Hash
    Run-PublicSetup 'candidate.exe'
    Verify-Payload $portable 'Alpha.283'
    if((Get-FileHash -LiteralPath $language).Hash -cne $langHash -or (Get-FileHash -LiteralPath $sentinel).Hash -cne $sentinelHash){throw 'Standalone upgrade changed stored settings or synthetic data.'}
    $app=Open-Owned $exe $candidateExeHash $candidateVersion
    Confirm-Locale $app 'Ouvir' $ptSettings
    Choose-Language $app $ptSettings @($ptLanguage,$portuguese) 'English' 'Listen' 'Settings'
    Close-Owned $app; $app=$null
    Select-Languages $exe $candidateExeHash $candidateVersion 'Installed Alpha.283'
    if((Get-FileHash -LiteralPath $sentinel).Hash -cne $sentinelHash){throw 'Synthetic upgrade data changed.'}
    Write-Output 'PUBLIC STANDALONE UPGRADE PASSED: actual .279 to .283 Setup, exact portable payload, preserved stored locale and synthetic data before .283 launch.'
    # Verify exact current portable binary with the same prior PT-BR preference,
    # then fail closed using a separate copied package with one changed asset.
    $asset='data\flutter_assets\assets\practice\affirmations-es.json'
    $intactAsset=Join-Path $portable $asset
    $corrupt=Join-Path $root 'candidate-corrupt'
    Expand-Archive -LiteralPath (Join-Path $PSScriptRoot 'candidate.zip') -DestinationPath $corrupt
    $corruptAsset=Join-Path $corrupt $asset
    $originalHash=(Get-FileHash -LiteralPath $intactAsset).Hash
    if((Get-FileHash -LiteralPath $corruptAsset).Hash -cne $originalHash){throw 'Corrupt fixture was not an exact byte copy.'}
    [IO.File]::AppendAllText($corruptAsset,"`n",[Text.UTF8Encoding]::new($false))
    if((Get-FileHash -LiteralPath $corruptAsset).Hash -ceq $originalHash){throw 'Corruption did not change bytes.'}
    $app=Open-Owned (Join-Path $portable 'ocf_preview.exe') $candidateExeHash $candidateVersion
    Confirm-Locale $app 'Ouvir' $ptSettings
    Choose-Language $app $ptSettings @($ptLanguage,$portuguese) 'English' 'Listen' 'Settings'
    Close-Owned $app; $app=$null
    Select-Languages (Join-Path $portable 'ocf_preview.exe') $candidateExeHash $candidateVersion 'Portable Alpha.283'
    $app=Open-Owned (Join-Path $corrupt 'ocf_preview.exe') $candidateExeHash $candidateVersion
    Confirm-Locale $app 'Listen' 'Settings'
    Invoke-Named $app @('Settings')
    Wait-Text $app 'App language'
    Wait-Text $app 'Changes the app'
    if([OcfWindowsAccessibility]::ContainsOwnedText($app.MainWindowHandle,[uint32]$app.Id,'Spanish and Brazilian Portuguese include provisional')){throw 'Corrupt pack admitted.'}
    Invoke-Named $app @('App language','Follow device','English')
    Wait-Text $app 'English'
    foreach($option in @($spanish,$portuguese,"Espa$([char]0xF1)ol","Portugu$([char]0xEA)s")){
        if([OcfWindowsAccessibility]::ContainsOwnedText($app.MainWindowHandle,[uint32]$app.Id,$option)){throw 'Corrupt pack offers a non-English locale.'}
    }
    Invoke-Named $app @('English') -Menu
    Confirm-Locale $app 'Listen' 'Settings'
    Close-Owned $app; $app=$null
    if((Get-FileHash -LiteralPath $intactAsset).Hash -cne $originalHash){throw 'Intact candidate package changed.'}
    Write-Output 'PUBLIC LOCALE ACCEPTANCE PASSED: actual .283 portable and installed Settings ES/PT-BR, cold persistence and corrupted public payload fail closed after prior PT-BR.'
}finally{Close-Owned $app}
