# SPDX-License-Identifier: Apache-2.0
# Only disposable standard-account private fixture A; public target is pinned and app-staged.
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
$data=Join-Path $local 'OCF Preview'
$exe=Join-Path $install 'ocf_preview.exe'
$marker=Join-Path $install 'ocf-install-channel.json'
$setupStaging=Join-Path $local 'OCF Setup Staging'
if(Test-Path -LiteralPath $setupStaging){throw 'Unexpected existing staging tree.'}
$fixtureVersion='0.1.0-alpha.1+1'
$source='73f3185ac491204caa500ecc868d1b2b29122b13'
$setupSha='242dab8a70d7157e420660eebe14afd6f2343183304ad8aea3a5ef1d823ccac3'
$receipt=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'fixture-receipt.json') | ConvertFrom-Json
if($receipt.source -cne $source -or $receipt.version -cne $fixtureVersion -or $receipt.kind -cne 'private-disposable-qa-not-public-release' -or
    $receipt.setup_sha256 -cnotmatch '^[0-9a-f]{64}$' -or $receipt.zip_sha256 -cnotmatch '^[0-9a-f]{64}$') {throw 'Private fixture source/identity receipt invalid.'}
foreach($entry in @(@{Name='fixture.zip';Hash=$receipt.zip_sha256},@{Name='fixture.exe';Hash=$receipt.setup_sha256})){
    if((Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $entry.Name)).Hash.ToLowerInvariant() -cne $entry.Hash){throw 'Private fixture bytes changed after host build.'}
}
Write-Output "Verified genuine standard user, private QA fixture source $source, synthetic ordinal 1, not a public Alpha.279 or production release."
$portable=Join-Path $root 'private-fixture-portable'
Expand-Archive -LiteralPath (Join-Path $PSScriptRoot 'fixture.zip') -DestinationPath $portable
$fixtureExeHash=(Get-FileHash -LiteralPath (Join-Path $portable 'ocf_preview.exe')).Hash
Add-Type -AssemblyName Accessibility
Add-Type -Path (Join-Path $PSScriptRoot 'accessibility.cs') -ReferencedAssemblies ([Accessibility.IAccessible].Assembly.Location)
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
        $rows=@(Get-Content -Raw -Encoding UTF8 -LiteralPath $body | ConvertFrom-Json)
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
    Wait-Text $App 'Open Windows setup'
    Write-Host 'Actual warning and separate Open/Copy choices visible before explicit Copy.'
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
    $setup=Start-Process -FilePath (Join-Path $PSScriptRoot 'fixture.exe') -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -PassThru
    if(!$setup.WaitForExit(45000) -or $setup.ExitCode -ne 0){throw 'Private QA Setup did not finish normally; no OS warning bypass attempted.'}
    Verify-Payload $portable 'Private exact-source QA A'
    $null=New-Item -ItemType Directory -Path $data -Force
    $appearance=Join-Path $data 'appearance-v1.txt'
    [IO.File]::WriteAllText($appearance,"dark`n")
    $appearanceHash=(Get-FileHash -LiteralPath $appearance).Hash
    $sentinel=Join-Path $data 'qa-private-updater-synthetic.txt'
    [IO.File]::WriteAllText($sentinel,'Synthetic disposable QA data')
    $sentinelHash=(Get-FileHash -LiteralPath $sentinel).Hash
    $app=Open-Owned $exe $fixtureExeHash $fixtureVersion
    Confirm-Locale $app 'Listen' 'Settings'
    $stage=Verify-PublicCopy $app
    if($app.HasExited){throw 'Private QA A exited during Copy handoff.'}
    if(@(Get-CimInstance Win32_Process -Filter "Name = 'ocf-preview_0.1.0-alpha.283_windows-x64-setup.exe'").Count -ne 0){throw 'Public staged Setup process unexpectedly observed before OS approval.'}
    Close-Owned $app; $app=$null
    if(!(Test-Path -LiteralPath $stage -PathType Leaf) -or (Get-FileHash -LiteralPath $stage).Hash.ToLowerInvariant() -cne $setupSha){throw 'Actual public staged .283 missing/changed after normal close.'}
    if((Get-Content -LiteralPath $stage -Stream 'Zone.Identifier') -notcontains 'ZoneId=3'){throw 'Internet ZoneId 3 changed after normal close.'}
    if((Get-FileHash -LiteralPath $exe).Hash -cne $fixtureExeHash -or (Get-FileHash -LiteralPath $sentinel).Hash -cne $sentinelHash -or (Get-FileHash -LiteralPath $appearance).Hash -cne $appearanceHash){throw 'Private QA binary or data changed despite no installation action.'}
    $app=Open-Owned $exe $fixtureExeHash $fixtureVersion
    Confirm-Locale $app 'Listen' 'Settings'
    Close-Owned $app; $app=$null
    Write-Output 'PRIVATE EXACT-SOURCE RUNTIME COPY PASSED: corrected A used actual public .283 inventory/notes, exact verified downloaded bytes/ZoneId 3 and clipboard handoff, normal close retained staged file and unchanged QA executable/appearance/synthetic data; A relaunched. No staged installer launch, OS prompt approval, signing or production release.'
}finally{Close-Owned $app}
