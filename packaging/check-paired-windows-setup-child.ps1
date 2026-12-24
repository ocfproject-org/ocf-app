#Requires -Version 5.1
param([Parameter(Mandatory)][string]$ExpectedSid)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if ($identity.User.Value -cne $ExpectedSid -or
    $identity.Groups.Value -contains 'S-1-5-32-544' -or
    !((whoami /groups /fo csv /nh) -match 'S-1-16-8192')) {
    throw 'The paired setup requires a standard-user medium-integrity token.'
}
# This fixed phase-only file is ACL-scoped to the disposable account. No user
# path, clipboard text, raw diagnostic contents or credentials are copied.
function Trace-Phase([ValidateSet('identity-verified','setup-a-start','setup-a-complete','a-launch-start','a-about-verified','blocked-b-start','blocked-b-verified','check-update-start','offer-visible','download-start','verified-dialog-visible','stage-hash-zone-verified','clipboard-ready','copy-click-start','copy-confirmation-visible','clipboard-read-start','clipboard-path-verified','no-shell-verified','normal-close-start','normal-close-verified','retained-hash-zone-verified','manual-installer-start','manual-installer-complete','b-launch-start','retention-verified')][string]$Phase) {
    [IO.File]::AppendAllText((Join-Path $PSScriptRoot 'phase.log'), $Phase + [Environment]::NewLine)
}
Trace-Phase 'identity-verified'
$local = [Environment]::GetFolderPath('LocalApplicationData')
if (!$local -or !$local.StartsWith($env:USERPROFILE + '\',[StringComparison]::OrdinalIgnoreCase)) {
    throw 'Normal dedicated profile unavailable.'
}
$env:LOCALAPPDATA = $local
$install = Join-Path $local 'Programs\OCF'
$data = Join-Path $local 'OCF Preview'
$env:OCF_PRIVATE_TEST_SETUP_B = Join-Path $PSScriptRoot 'b.exe'
$env:OCF_PRIVATE_UPDATER_QA_TRACE = Join-Path $local 'ocf-synthetic-update-trace.txt'
$exe = Join-Path $install 'ocf_preview.exe'
if ((Test-Path -LiteralPath $install) -or (Test-Path -LiteralPath $data)) {
    throw 'Unexpected existing fixture; refusing to touch profile.'
}
Add-Type -AssemblyName Accessibility
# Identical .NET Framework / Accessibility pairing to the verified #297 host.
Add-Type -Path (Join-Path $PSScriptRoot 'accessibility.cs') -ReferencedAssemblies ([Accessibility.IAccessible].Assembly.Location)
function Launch-App([int]$Build) {
    if ([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).ProductVersion -cne "0.1.0-alpha.$Build+$Build") {
        throw 'Installed executable version did not match the exact fixture.'
    }
    $app = Start-Process -FilePath $exe -WorkingDirectory $install -PassThru
    $until = [DateTime]::UtcNow.AddSeconds(30)
    do {
        Start-Sleep -Milliseconds 300; $app.Refresh()
        if ($app.HasExited) { throw 'Setup-installed app exited early.' }
    } until ($app.MainWindowHandle -ne 0 -or [DateTime]::UtcNow -ge $until)
    if ($app.MainWindowHandle -eq 0 -or $app.MainWindowTitle -cne 'OCF Preview') { throw 'No app-owned window observed.' }
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId = $($app.Id)"
    $owner = Invoke-CimMethod -InputObject $proc -MethodName GetOwnerSid
    if ($owner.ReturnValue -ne 0 -or $owner.Sid -cne $ExpectedSid) { throw 'Wrong app owner.' }
    $app
}
function Close-App($app) {
    if (!$app -or $app.HasExited) { return }
    $posted = $app.CloseMainWindow()
    $exited = $app.WaitForExit(12000)
    Write-Host "Normal close requested=$posted; process exited=$exited"
    if (!$exited) { throw 'Application did not close normally.' }
}
function Setup([string]$Name, [switch]$RequireSetupActive, [switch]$VerifiedStaged) {
    $path = if ($VerifiedStaged) { $Name } else { Join-Path $PSScriptRoot $Name }
    $proc = Start-Process -FilePath $path -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -PassThru
    if ($RequireSetupActive) {
        $seen = $false
        $until = [DateTime]::UtcNow.AddSeconds(35)
        do {
            if (Is-Locked 'Local\OCFProject.OCF.Windows.User.SetupActive') { $seen = $true }
            Start-Sleep -Milliseconds 100
            $proc.Refresh()
        } until ($proc.HasExited -or [DateTime]::UtcNow -ge $until)
        if (!$seen -or !$proc.HasExited -or
            (Is-Locked 'Local\OCFProject.OCF.Windows.User.SetupActive')) {
            throw 'Could not prove actual Inno SetupActive ownership and release.'
        }
        Write-Host 'Actual Setup B held the agreed SetupActive mutex and released it on exit.'
    } elseif (!$proc.WaitForExit(35000)) { throw 'Installer did not return in bounded time.' }
    return $proc.ExitCode
}
function Route-About($App) {
    if (![OcfWindowsAccessibility]::RequestForeground($App.MainWindowHandle,[uint32]$App.Id)) {
        throw 'Cannot activate owned app window.'
    }
    for ($i = 0; $i -lt 24; $i++) {
        if ([OcfWindowsAccessibility]::EnterIfFocused($App.MainWindowHandle,[uint32]$App.Id,'Settings')) { break }
        if (![OcfWindowsAccessibility]::AdvanceFocus($App.MainWindowHandle,[uint32]$App.Id,$false,$false)) {
            throw 'App lost input ownership.'
        }
        Start-Sleep -Milliseconds 180
    }
    $until = [DateTime]::UtcNow.AddSeconds(12)
    do {
        if ([OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'About OCF') -and
            [OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'Check for Windows updates')) {
            return
        }
        Start-Sleep -Milliseconds 200
    } until ([DateTime]::UtcNow -ge $until)
    throw 'Could not verify the real installer Settings About updater entry.'
}
function Invoke-VerifiedAction($App, [string]$Caption, [int]$Steps = 36) {
    if (![OcfWindowsAccessibility]::RequestForeground($App.MainWindowHandle,[uint32]$App.Id)) {
        throw "Could not activate owned app before $Caption."
    }
    for ($i=0; $i -lt $Steps; $i++) {
        if ([OcfWindowsAccessibility]::EnterIfFocused($App.MainWindowHandle,[uint32]$App.Id,$Caption)) { return }
        if (![OcfWindowsAccessibility]::AdvanceFocus($App.MainWindowHandle,[uint32]$App.Id,$false,$false)) {
            throw "Lost app-owned input before $Caption."
        }
        Start-Sleep -Milliseconds 160
    }
    throw "Verified keyboard focus could not reach $Caption."
}
function Wait-OwnedCaption($App, [string]$Text, [int]$Seconds = 20) {
    $until = [DateTime]::UtcNow.AddSeconds($Seconds)
    do {
        $App.Refresh()
        if ([OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,$Text)) {
            return
        }
        Start-Sleep -Milliseconds 180
    } until ([DateTime]::UtcNow -ge $until)
    throw "Visible app caption unavailable: $Text."
}
function Copy-ViaApp($App) {
    Trace-Phase 'check-update-start'
    Invoke-VerifiedAction $App 'Check for Windows updates'
    Wait-OwnedCaption $App 'Synthetic B update note.'
    Trace-Phase 'offer-visible'
    Trace-Phase 'download-start'
    Invoke-VerifiedAction $App 'Download setup'
    Start-Sleep -Milliseconds 1100
    $tracePath = $env:OCF_PRIVATE_UPDATER_QA_TRACE
    if ((Test-Path -LiteralPath $tracePath) -and
        !(Get-Content -LiteralPath $tracePath | Where-Object { $_ -ceq 'download-activated' }) -and
        [OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'Synthetic B update note.')) {
        if ([OcfWindowsAccessibility]::SpaceIfFocused($App.MainWindowHandle,[uint32]$App.Id,'Download setup')) {
            Write-Host 'Confirmed same app dialog remained and used Space on the exact focused Download button.'
        }
    }
    try {
        $wait = [DateTime]::UtcNow.AddSeconds(270)
        do {
            $App.Refresh()
            $unsigned = [OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'This installer is unsigned')
            if ($unsigned) { break }
            $problem = [OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'Could not verify the Windows update')
            if ($problem) {
                if ([OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'GitHub')) {
                    Write-Host 'Verified visible app failure and official GitHub fallback; no browser or setup opened.'
                }
                throw 'App rejected staging before Open approval; see exact private phases.'
            }
            Start-Sleep -Milliseconds 160
        } until ([DateTime]::UtcNow -ge $wait)
        if (!$unsigned) { throw 'Timed out before signed status or fallback.' }
        Trace-Phase 'verified-dialog-visible'
    } finally {
        if (Test-Path -LiteralPath $env:OCF_PRIVATE_UPDATER_QA_TRACE -PathType Leaf) {
            Get-Content -LiteralPath $env:OCF_PRIVATE_UPDATER_QA_TRACE |
                Where-Object { $_ -cmatch '^(receipt-verified|slot-allocated|setup-bytes-verified|attachment-allowed|attachment-denied|setup-ready|attachment-hr-[0-9A-F]{8}|dialog-download-shown|dialog-open-shown|download-activated|open-activated|stage-entered|app-catch)$' } |
                ForEach-Object { Write-Host "Private updater phase: $_" }
        }
    }
    $staged = @(Get-ChildItem -LiteralPath (Join-Path $local 'OCF Setup Staging') -Recurse -File -Filter 'ocf-preview_0.1.0-alpha.274_windows-x64-setup.exe')
    if ($staged.Count -ne 1 -or
        (Get-FileHash -LiteralPath $staged[0].FullName).Hash -cne
        (Get-FileHash -LiteralPath $env:OCF_PRIVATE_TEST_SETUP_B).Hash) {
        throw 'App did not verify and stage exact synthetic B bytes.'
    }
    $stagePath = $staged[0].FullName
    $zone = Get-Content -LiteralPath $stagePath -Stream 'Zone.Identifier' -ErrorAction SilentlyContinue
    if ($zone -notcontains 'ZoneId=3') { throw 'Internet ZoneId 3 was not observed on the staged file; no policy alteration attempted.' }
    Trace-Phase 'stage-hash-zone-verified'
    Write-Host 'Verified Internet ZoneId 3 on app-staged setup.'
    # Only the disposable account's clipboard is used. Match the exact verified
    # absolute path and the visible confirmation; never log clipboard contents.
    Add-Type -AssemblyName System.Windows.Forms
    if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
        throw 'Clipboard test requires the standard-user STA.'
    }
    # The new random staging slot in the fresh profile gives a unique expected
    # path; do not prepopulate or alter the clipboard from the test harness.
    Trace-Phase 'clipboard-ready'
    Trace-Phase 'copy-click-start'
    Invoke-VerifiedAction $App 'Copy installer path'
    Wait-OwnedCaption $App 'Installer path copied.'
    Trace-Phase 'copy-confirmation-visible'
    Trace-Phase 'clipboard-read-start'
    $until = [DateTime]::UtcNow.AddSeconds(8)
    $copied = $null
    do {
        try { $copied = [System.Windows.Forms.Clipboard]::GetText() }
        catch [System.Runtime.InteropServices.ExternalException] { $copied = $null }
        if ($copied -ceq $stagePath) { break }
        Start-Sleep -Milliseconds 160
    } until ([DateTime]::UtcNow -ge $until)
    if ($copied -cne $stagePath) { throw 'Clipboard did not contain the exact verified staged path.' }
    Trace-Phase 'clipboard-path-verified'
    if ([OcfWindowsAccessibility]::ContainsOwnedText($App.MainWindowHandle,[uint32]$App.Id,'Open Windows setup')) {
        throw 'Direct Open remains offered after the explicit manual handoff.'
    }
    if (Test-Path -LiteralPath $tracePath -PathType Leaf) {
        if (Get-Content -LiteralPath $tracePath | Where-Object { $_ -cmatch '^(open-activated|shell-request-entered|native-before-shell-[0-9A-F]{8})$' }) {
            throw 'Manual copy unexpectedly started direct native shell launch.'
        }
    }
    Trace-Phase 'no-shell-verified'
    Write-Host 'Verified explicit Copy installer path: exact clipboard path and visible confirmation; direct shell was not requested.'
    return $stagePath
}
function Save-OwnedScreenshot($App) {
    try {
        if (![OcfWindowsAccessibility]::RequestForeground($App.MainWindowHandle,[uint32]$App.Id)) { return }
        Add-Type -AssemblyName System.Drawing
        Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class OcfFixtureCapture {
  [StructLayout(LayoutKind.Sequential)]
  public struct Rect { public int L,T,R,B; }
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hwnd, out Rect rect);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr dc, uint flags);
}
"@
        $rect = [OcfFixtureCapture+Rect]::new()
        if (![OcfFixtureCapture]::GetClientRect($App.MainWindowHandle,[ref]$rect)) { return }
        $w = $rect.R - $rect.L
        $h = $rect.B - $rect.T
        if ($w -lt 320 -or $w -gt 2400 -or $h -lt 240 -or $h -gt 1800) { return }
        $bitmap = [Drawing.Bitmap]::new($w,$h)
        try {
            $graphics = [Drawing.Graphics]::FromImage($bitmap)
            try {
                $dc = $graphics.GetHdc()
                try { $ok = [OcfFixtureCapture]::PrintWindow($App.MainWindowHandle,$dc,3) }
                finally { $graphics.ReleaseHdc($dc) }
            } finally { $graphics.Dispose() }
            if (!$ok) { return }
            $colors = [Collections.Generic.HashSet[int]]::new()
            for ($y=5;$y -lt $h;$y+=13) {
                for ($x=5;$x -lt $w;$x+=13) {
                    $null = $colors.Add($bitmap.GetPixel($x,$y).ToArgb())
                }
            }
            if ($colors.Count -lt 12) { return }
            $bitmap.Save((Join-Path $local 'ocf-paired-settings.png'),[Drawing.Imaging.ImageFormat]::Png)
            Write-Output 'Captured nonblank client-only screenshot of the verified synthetic app window.'
        } finally { $bitmap.Dispose() }
    } catch {
        Write-Output 'Client-only screenshot unavailable; no substitute captured.'
    }
}
# Inno's documented AppMutex prompt offers Cancel. Inspect only the owned
# installer window and dispatch only its identified native Cancel control.
Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
using System.Collections.Generic;
public static class OcfSetupPrompt {
  private delegate bool Visit(IntPtr hwnd, IntPtr data);
  [DllImport("user32.dll")] private static extern bool EnumChildWindows(IntPtr root, Visit visit, IntPtr data);
  [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] private static extern int GetWindowText(IntPtr hwnd, StringBuilder text, int max);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] private static extern int GetClassName(IntPtr hwnd, StringBuilder text, int max);
  [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hwnd);
  [DllImport("user32.dll")] private static extern bool IsWindowEnabled(IntPtr hwnd);
  [DllImport("user32.dll")] private static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint message, UIntPtr wp, IntPtr lp, uint flags, uint timeout, out UIntPtr result);
  [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageTimeoutW")]
  private static extern IntPtr ReadCaption(IntPtr hwnd, uint message, UIntPtr wp, StringBuilder lp, uint flags, uint timeout, out UIntPtr result);
  private static bool Owned(IntPtr hwnd, uint pid) {
    uint owner; GetWindowThreadProcessId(hwnd, out owner);
    return owner == pid && IsWindowVisible(hwnd);
  }
  public static string Responsiveness(IntPtr hwnd, uint pid) {
    if (!Owned(hwnd, pid)) return "not-observed";
    UIntPtr ignored;
    return SendMessageTimeout(hwnd, 0, UIntPtr.Zero, IntPtr.Zero, 2, 1000, out ignored) == IntPtr.Zero
      ? "no-WM_NULL-reply" : "WM_NULL-replied";
  }
  public static bool Cancel(IntPtr hwnd, uint pid, bool accessibleRunning) {
    if (!Owned(hwnd, pid)) return false;
    var candidates = new List<IntPtr>();
    bool running = false;
    EnumChildWindows(hwnd, (child, ignored) => {
      if (!Owned(child, pid)) return true;
      var text = new StringBuilder(1024);
      var kind = new StringBuilder(128);
      UIntPtr copied;
      if (GetWindowText(child, text, text.Capacity) == 0)
        ReadCaption(child, 0x000D, new UIntPtr((uint)text.Capacity), text, 2, 350, out copied);
      GetClassName(child, kind, kind.Capacity);
      string value = text.ToString().Replace("&", "").Trim();
      if (value.IndexOf("is currently running", StringComparison.OrdinalIgnoreCase) >= 0 &&
          value.IndexOf("OCF Preview", StringComparison.OrdinalIgnoreCase) >= 0) running = true;
      if (value == "Cancel" && kind.ToString().EndsWith("Button", StringComparison.Ordinal) &&
          IsWindowEnabled(child)) candidates.Add(child);
      return true;
    }, IntPtr.Zero);
    if (!(running || accessibleRunning) || candidates.Count != 1 || !Owned(candidates[0], pid)) return false;
    UIntPtr result;
    return SendMessageTimeout(candidates[0], 0x00F5, UIntPtr.Zero, IntPtr.Zero, 2, 2000, out result) != IntPtr.Zero;
  }
}
"@
function Cancel-InAppUpgrade([string]$StagePath, $App) {
    $appWindow = $App.MainWindowHandle
    $until = [DateTime]::UtcNow.AddSeconds(25)
    $seen = [Collections.Generic.HashSet[uint32]]::new()
    $clicked = $false
    $trustPrompt = $false
    do {
        $rows = Get-CimInstance Win32_Process
        foreach ($trust in @($rows | Where-Object { $_.Name -in @('smartscreen.exe','rundll32.exe','explorer.exe','consent.exe','OpenWith.exe') })) {
            $owner = Invoke-CimMethod -InputObject $trust -MethodName GetOwnerSid -ErrorAction SilentlyContinue
            if (!$owner -or $owner.ReturnValue -ne 0 -or $owner.Sid -cne $ExpectedSid) { continue }
            $window = Get-Process -Id $trust.ProcessId -ErrorAction SilentlyContinue
            if ($window -and $window.MainWindowTitle -in @('Open File - Security Warning','Windows protected your PC','Microsoft Defender SmartScreen','User Account Control')) {
                $trustPrompt = $true
            }
        }
        foreach ($row in $rows) {
            if ($row.ExecutablePath -ieq $StagePath -or
                $seen.Contains([uint32]$row.ParentProcessId)) {
                $null = $seen.Add([uint32]$row.ProcessId)
            }
        }
        foreach ($row in $rows) {
            if (!$seen.Contains([uint32]$row.ProcessId)) { continue }
            $owner = Invoke-CimMethod -InputObject $row -MethodName GetOwnerSid -ErrorAction SilentlyContinue
            if (!$owner -or $owner.ReturnValue -ne 0 -or $owner.Sid -cne $ExpectedSid) { continue }
            $win = Get-Process -Id $row.ProcessId -ErrorAction SilentlyContinue
            if (!$win -or $win.MainWindowHandle -eq 0) { continue }
            $hwnd = $win.MainWindowHandle
            $idValue = [uint32]$win.Id
            $accessible = [OcfWindowsAccessibility]::ContainsOwnedText($hwnd,$idValue,'is currently running') -and
                [OcfWindowsAccessibility]::ContainsOwnedText($hwnd,$idValue,'OCF Preview')
            if ([OcfSetupPrompt]::Cancel($hwnd,$idValue,$accessible)) {
                $clicked = $true
                break
            }
        }
        if (!$clicked) { Start-Sleep -Milliseconds 250 }
    } until ($clicked -or [DateTime]::UtcNow -ge $until)
    if (!$clicked) {
        Write-Host ("App platform window: " + [OcfSetupPrompt]::Responsiveness($appWindow,[uint32]$App.Id))
        if ($trustPrompt) { Write-Host 'Observed a Windows trust dialog owned by the disposable account; left unmodified.' }
        else { Write-Host 'No known owned Windows trust dialog caption was confirmed.' }
        throw 'Native owned Inno prompt was not reached from approved app flow; no system security warning bypass attempted.'
    }
}
function Is-Locked ([string]$Name = 'Local\OCFProject.OCF.Windows.User.Update') {
    try {
        $lock = [Threading.Mutex]::OpenExisting($Name)
        $lock.Dispose()
        $true
    } catch [Threading.WaitHandleCannotBeOpenedException] {
        $false
    }
}
$app = $null
try {
    Trace-Phase 'setup-a-start'
    if ((Setup 'a.exe') -ne 0) { throw 'A installer failed.' }
    Trace-Phase 'setup-a-complete'
    $null = New-Item -ItemType Directory -Path $data -Force
    $appearance = Join-Path $data 'appearance-v1.txt'
    [IO.File]::WriteAllText($appearance, "dark`n")
    $appearanceHash = (Get-FileHash -LiteralPath $appearance).Hash
    Trace-Phase 'a-launch-start'
    $app = Launch-App 273
    Route-About $app
    Trace-Phase 'a-about-verified'
    Write-Output 'Verified real standard-user Settings About updater entry on Setup-installed A.'
    Save-OwnedScreenshot $app
    if (!(Is-Locked)) { throw 'Installed instance did not establish the cooperative mutex.' }
    $sentinel = Join-Path $data 'ocf-paired-synthetic.txt'
    'OCF synthetic upgrade retention fixture' | Set-Content -LiteralPath $sentinel
    $aHash = (Get-FileHash -LiteralPath $exe).Hash
    $dataHash = (Get-FileHash -LiteralPath $sentinel).Hash
    Trace-Phase 'blocked-b-start'
    $blocked = Setup 'b.exe'
    $app.Refresh()
    if ($blocked -eq 0 -or $app.HasExited -or
        (Get-FileHash -LiteralPath $exe).Hash -cne $aHash -or
        (Get-FileHash -LiteralPath $sentinel).Hash -cne $dataHash) {
        throw 'Running A was not protected from Setup B.'
    }
    Trace-Phase 'blocked-b-verified'
    Write-Output 'Setup B was blocked while A ran; A and synthetic data remained unchanged.'
    $stagedPath = Copy-ViaApp $app
    $zone = Get-Content -LiteralPath $stagedPath -Stream 'Zone.Identifier' -ErrorAction SilentlyContinue
    $app.Refresh()
    if ($app.HasExited -or !(Is-Locked) -or
        (Get-FileHash -LiteralPath $exe).Hash -cne $aHash -or
        (Get-FileHash -LiteralPath $sentinel).Hash -cne $dataHash) {
        throw 'Copying the verified path disturbed A or its data.'
    }
    # No native shell cancellation assertion in this independent manual lane.
    # The original direct-launch proof and its failure remain on #407.
    Trace-Phase 'normal-close-start'
    Close-App $app
    $app = $null
    Trace-Phase 'normal-close-verified'
    if (Is-Locked) { throw 'Mutex persisted after normal app exit.' }
    if (!(Test-Path -LiteralPath $stagedPath -PathType Leaf) -or
        (Get-FileHash -LiteralPath $stagedPath).Hash -cne
        (Get-FileHash -LiteralPath $env:OCF_PRIVATE_TEST_SETUP_B).Hash) {
        throw 'Copied exact verified installer was not retained after normal close.'
    }
    $zoneAfterClose = Get-Content -LiteralPath $stagedPath -Stream 'Zone.Identifier' -ErrorAction SilentlyContinue
    if ($zone -notcontains 'ZoneId=3' -or $zoneAfterClose -notcontains 'ZoneId=3') {
        throw 'Internet Zone marker changed after normal close.'
    }
    Trace-Phase 'retained-hash-zone-verified'
    # Manual fixture action after copy, normal close and rehash. Do not unblock
    # the Internet file, modify policy, or automate any OS trust confirmation.
    Trace-Phase 'manual-installer-start'
    if ((Setup $stagedPath -RequireSetupActive -VerifiedStaged) -ne 0) { throw 'Exact app-staged B installer failed after normal close.' }
    Trace-Phase 'manual-installer-complete'
    Trace-Phase 'b-launch-start'
    $app = Launch-App 274
    if ((Get-FileHash -LiteralPath $exe).Hash -ceq $aHash -or
        (Get-FileHash -LiteralPath $sentinel).Hash -cne $dataHash) {
        throw 'Upgrade did not replace executable or retain exact synthetic data.'
    }
    Route-About $app
    if ((Get-FileHash -LiteralPath $appearance).Hash -cne $appearanceHash) {
        throw 'Upgrade changed app-readable Appearance setting.'
    }
    Trace-Phase 'retention-verified'
    Write-Output 'Verified exact Setup-installed B relaunched after normal close with identical app-data bytes.'
} finally {
    try { Close-App $app }
    catch { Write-Host 'Normal cleanup close failed; disposable host cleanup remains responsible.' }
}
