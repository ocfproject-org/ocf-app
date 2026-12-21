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
$local = [Environment]::GetFolderPath('LocalApplicationData')
if (!$local -or !$local.StartsWith($env:USERPROFILE + '\',[StringComparison]::OrdinalIgnoreCase)) {
    throw 'Normal dedicated profile unavailable.'
}
$env:LOCALAPPDATA = $local
$install = Join-Path $local 'Programs\OCF'
$data = Join-Path $local 'OCF Preview'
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
    if ($app -and !$app.HasExited -and (!$app.CloseMainWindow() -or !$app.WaitForExit(12000))) {
        throw 'Application did not close normally.'
    }
}
function Setup([string]$Name, [switch]$RequireSetupActive) {
    $proc = Start-Process -FilePath (Join-Path $PSScriptRoot $Name) -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -PassThru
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
        Write-Output 'Actual Setup B held the agreed SetupActive mutex and released it on exit.'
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
function Cancel-Running-Upgrade {
    $starter = Start-Process -FilePath (Join-Path $PSScriptRoot 'b.exe') -ArgumentList @('/NORESTART') -PassThru
    $until = [DateTime]::UtcNow.AddSeconds(20)
    $seen = [Collections.Generic.HashSet[uint32]]::new()
    $null = $seen.Add([uint32]$starter.Id)
    $clicked = $false
    do {
        $rows = Get-CimInstance Win32_Process
        foreach ($row in $rows) {
            if ($seen.Contains([uint32]$row.ParentProcessId)) {
                $null = $seen.Add([uint32]$row.ProcessId)
            }
        }
        foreach ($row in $rows) {
            if (!$seen.Contains([uint32]$row.ProcessId)) { continue }
            $owner = Invoke-CimMethod -InputObject $row -MethodName GetOwnerSid -ErrorAction SilentlyContinue
            if (!$owner -or $owner.ReturnValue -ne 0 -or $owner.Sid -cne $ExpectedSid) { continue }
            $window = Get-Process -Id $row.ProcessId -ErrorAction SilentlyContinue
            if (!$window -or $window.MainWindowHandle -eq 0) { continue }
            $handle = $window.MainWindowHandle
            $pidValue = [uint32]$window.Id
            $accessibleRunning = [OcfWindowsAccessibility]::ContainsOwnedText($handle,$pidValue,'is currently running') -and
                [OcfWindowsAccessibility]::ContainsOwnedText($handle,$pidValue,'OCF Preview')
            if ([OcfSetupPrompt]::Cancel($handle,$pidValue,$accessibleRunning)) {
                $clicked = $true
                break
            }
        }
        if (!$clicked) { Start-Sleep -Milliseconds 250 }
    } until ($clicked -or $starter.HasExited -or [DateTime]::UtcNow -ge $until)
    if (!$clicked -or !$starter.WaitForExit(12000) -or $starter.ExitCode -eq 0) {
        throw 'Did not verify explicit native Cancel on the mutex prompt.'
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
    if ((Setup 'a.exe') -ne 0) { throw 'A installer failed.' }
    $app = Launch-App 246
    Route-About $app
    Write-Output 'Verified real standard-user Settings About updater entry on Setup-installed A.'
    Save-OwnedScreenshot $app
    if (!(Is-Locked)) { throw 'Installed instance did not establish the cooperative mutex.' }
    $sentinel = Join-Path $data 'ocf-paired-synthetic.txt'
    'OCF synthetic upgrade retention fixture' | Set-Content -LiteralPath $sentinel
    $aHash = (Get-FileHash -LiteralPath $exe).Hash
    $dataHash = (Get-FileHash -LiteralPath $sentinel).Hash
    $blocked = Setup 'b.exe'
    $app.Refresh()
    if ($blocked -eq 0 -or $app.HasExited -or
        (Get-FileHash -LiteralPath $exe).Hash -cne $aHash -or
        (Get-FileHash -LiteralPath $sentinel).Hash -cne $dataHash) {
        throw 'Running A was not protected from Setup B.'
    }
    Write-Output 'Setup B was blocked while A ran; A and synthetic data remained unchanged.'
    Cancel-Running-Upgrade
    $app.Refresh()
    if ($app.HasExited -or !(Is-Locked) -or
        (Get-FileHash -LiteralPath $exe).Hash -cne $aHash -or
        (Get-FileHash -LiteralPath $sentinel).Hash -cne $dataHash) {
        throw 'Cancel disturbed A or its data.'
    }
    Write-Output 'Clicked real Cancel on the owned Inno AppMutex prompt; A remained active and its executable/data hashes were unchanged.'
    Close-App $app
    $app = $null
    if (Is-Locked) { throw 'Mutex persisted after normal app exit.' }
    if ((Setup 'b.exe' -RequireSetupActive) -ne 0) { throw 'B installer failed after normal close.' }
    $app = Launch-App 247
    if ((Get-FileHash -LiteralPath $exe).Hash -ceq $aHash -or
        (Get-FileHash -LiteralPath $sentinel).Hash -cne $dataHash) {
        throw 'Upgrade did not replace executable or retain exact synthetic data.'
    }
    Route-About $app
    Write-Output 'Verified exact Setup-installed B relaunched after normal close with identical app-data bytes.'
} finally {
    Close-App $app
}
