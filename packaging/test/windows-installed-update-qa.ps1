#Requires -Version 7.0
param([Parameter(Mandatory)][string]$Root,[Parameter(Mandatory)][string]$ExpectedSid)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
if($identity.User.Value -cne $ExpectedSid -or $identity.Groups.Value -contains 'S-1-5-32-544' -or !(whoami /groups /fo csv /nh | Select-String 'S-1-16-8192')){throw 'Expected disposable medium-integrity standard account.'}
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes

# Flutter exposes accessibility through its client child HWND as well as the
# top-level runner. Query the actual process windows rather than assume the
# top-level UIA provider aggregates its complete tree.
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class OcfFixtureWin {
  private delegate bool EnumProc(IntPtr h, IntPtr p);
  [DllImport("user32.dll")] private static extern bool EnumChildWindows(IntPtr h, EnumProc cb, IntPtr p);
  [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc cb, IntPtr p);
  [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] private static extern IntPtr GetThreadDesktop(uint tid);
  [DllImport("kernel32.dll")] private static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] private static extern IntPtr GetProcessWindowStation();
  [DllImport("user32.dll", SetLastError=true)] private static extern IntPtr OpenInputDesktop(uint flags, bool inherit, uint access);
  [DllImport("user32.dll")] private static extern bool CloseDesktop(IntPtr h);
  [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  private static extern bool GetUserObjectInformation(IntPtr h, int index, StringBuilder name, uint length, out uint needed);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] private static extern int GetClassName(IntPtr h, StringBuilder name, int count);
  [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] private static extern int GetWindowText(IntPtr h, StringBuilder text, int count);
  public static IntPtr[] VisibleDesktopWindows() {
    var windows = new List<IntPtr>();
    EnumWindows((h,p) => { if (IsWindowVisible(h)) windows.Add(h); return true; }, IntPtr.Zero);
    return windows.ToArray();
  }
  [DllImport("oleacc.dll")] private static extern int AccessibleObjectFromWindow(IntPtr h, uint obj, ref Guid iid, out IntPtr result);
  public static string ClientAccessibility(IntPtr h) {
    var iid = new Guid("618736E0-3C3D-11CF-810C-00AA00389B71");
    IntPtr p; var hr = AccessibleObjectFromWindow(h,0xFFFFFFFCU,ref iid,out p);
    try { return "MSAA OBJID_CLIENT HRESULT=0x" + hr.ToString("X8") + " returned=" + (p != IntPtr.Zero); }
    finally { if(p != IntPtr.Zero) Marshal.Release(p); }
  }
  public static IntPtr[] Windows(IntPtr root, int pid) {
    var result = new List<IntPtr>();
    if (root != IntPtr.Zero) result.Add(root);
    EnumWindows((h,p) => {
      uint owner; GetWindowThreadProcessId(h,out owner);
      if (owner == (uint)pid && !result.Contains(h)) result.Add(h);
      return true;
    }, IntPtr.Zero);
    foreach(var top in result.ToArray()) {
      EnumChildWindows(top, (h,p) => {
        uint owner; GetWindowThreadProcessId(h,out owner);
        if (owner == (uint)pid && !result.Contains(h)) result.Add(h);
        return true;
      }, IntPtr.Zero);
    }
    return result.ToArray();
  }
  private static string ObjectName(IntPtr h) {
    if (h == IntPtr.Zero) return "(unavailable)";
    uint needed; var name = new StringBuilder(256);
    return GetUserObjectInformation(h,2,name,512,out needed) ? name.ToString() : "(inaccessible)";
  }
  public static string DesktopInfo() {
    var input = OpenInputDesktop(0,false,1); // DESKTOP_READOBJECTS only.
    var error = input == IntPtr.Zero ? Marshal.GetLastWin32Error() : 0;
    try {
      return "station=" + ObjectName(GetProcessWindowStation()) +
        " threadDesktop=" + ObjectName(GetThreadDesktop(GetCurrentThreadId())) +
        " inputDesktop=" + ObjectName(input) + " inputError=" + error;
    } finally { if (input != IntPtr.Zero) CloseDesktop(input); }
  }
  public static string WindowInfo(IntPtr h) {
    var name = new StringBuilder(256); GetClassName(h,name,name.Capacity);
    uint owner; var tid = GetWindowThreadProcessId(h,out owner);
    var title = new StringBuilder(512); GetWindowText(h,title,title.Capacity);
    return "hwnd=" + h + " class=" + name + " title=" + title + " pid=" + owner +
      " visible=" + IsWindowVisible(h) + " desktop=" + ObjectName(GetThreadDesktop(tid));
  }
}
'@
$env:OCF_WINDOWS_SETUP_FIXTURE_ROOT=$Root
$loc=Join-Path $env:LOCALAPPDATA 'Programs\OCF'
$data=Join-Path $env:LOCALAPPDATA 'OCF Preview'
$stage=Join-Path $env:LOCALAPPDATA 'OCF Setup Staging'
$mode=Join-Path $env:LOCALAPPDATA 'ocf-fixture-mode.txt'
$status=Join-Path $env:LOCALAPPDATA 'ocf-fixture-status.jsonl'
$nativeTrace=Join-Path $env:LOCALAPPDATA 'ocf-fixture-native-setup.log'
$script:observedProcesses=@{}
$script:observedWindows=@{}
$actions=Join-Path $env:LOCALAPPDATA 'ocf-fixture-actions'
$script:sequence=0
$exe=Join-Path $loc 'ocf_preview.exe'
$base=Join-Path $Root 'ocf-preview_0.1.0-alpha.48001_windows-x64-setup.exe'
$candidate=Join-Path $Root 'ocf-preview_0.1.0-alpha.48002_windows-x64-setup.exe'
$sentinel=Join-Path $data 'qa-synthetic.txt'
$uninstaller=Join-Path $loc 'unins000.exe'
foreach($p in @($loc,$data,$stage,$mode,$status,$actions)){if(Test-Path -LiteralPath $p){throw "Existing fixture: $p"}}
function Await([scriptblock]$Probe,[string]$Label,[int]$Seconds=35) {
  $deadline=[DateTime]::UtcNow.AddSeconds($Seconds)
  do {$value=& $Probe; if($value){return $value}; Start-Sleep -Milliseconds 400}while([DateTime]::UtcNow -lt $deadline)
  throw "Timed out: $Label"
}
function Find([Diagnostics.Process]$P,[string]$Name,[bool]$RequireInvoke=$false) {
  $P.Refresh()
  if($P.HasExited){return $null}
  $cond=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::NameProperty,$Name)
  foreach($hwnd in [OcfFixtureWin]::Windows($P.MainWindowHandle,$P.Id)){
    try {
      $window=[Windows.Automation.AutomationElement]::FromHandle($hwnd)
      $matches=$window.FindAll([Windows.Automation.TreeScope]::Subtree,$cond)
      foreach($el in $matches){
        if(!$el.Current.IsEnabled){continue}
        if($RequireInvoke){
          $testPattern=$null
          if(!$el.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$testPattern)){continue}
        }
        return $el
      }
    }catch [Windows.Automation.ElementNotAvailableException]{}
  }
  return $null
}
function Report-Ui([Diagnostics.Process]$P) {
  Write-Host ("UserInteractive="+[Environment]::UserInteractive)
  Write-Host ([OcfFixtureWin]::DesktopInfo())
  if(Test-Path -LiteralPath $status){
    Write-Host 'Latest in-process admission and semantic labels:'
    Get-Content -LiteralPath $status -Tail 2 | Write-Host
  }else{Write-Host 'Fixture did not create its startup diagnostic.'}
  $P.Refresh()
  Write-Host "App PID=$($P.Id) session=$($P.SessionId) exited=$($P.HasExited) title=$($P.MainWindowTitle)"
  if($P.HasExited){Write-Host "App exit code=$($P.ExitCode)";return}
  foreach($hwnd in [OcfFixtureWin]::Windows($P.MainWindowHandle,$P.Id)){
    Write-Host ([OcfFixtureWin]::WindowInfo($hwnd))
    Write-Host ([OcfFixtureWin]::ClientAccessibility($hwnd))
    try{
      $window=[Windows.Automation.AutomationElement]::FromHandle($hwnd)
      $nodes=$window.FindAll([Windows.Automation.TreeScope]::Subtree,[Windows.Automation.Condition]::TrueCondition)
      Write-Host "UIA nodes=$($nodes.Count)"
      for($i=0;$i -lt [Math]::Min($nodes.Count,80);$i++){
        $n=$nodes.Item($i)
        try{Write-Host ("  name={0}; role={1}; class={2}; offscreen={3}" -f $n.Current.Name,$n.Current.ControlType.ProgrammaticName,$n.Current.ClassName,$n.Current.IsOffscreen)}catch{}
      }
    }catch{Write-Host "UIA diagnostic error: $($_.Exception.Message)"}
  }
}
function Click([Diagnostics.Process]$P,[string]$Name) {
  try{
    $el=Await {Find $P $Name $true} "UI element $Name"
    $pattern=$null
    if(!$el.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$pattern)){throw "Not invokable: $Name"}
  }catch{
    if($P.Id -ne $p.Id){Report-Ui $P}
    throw
  }
  # Do not retry an action: only the read-only control lookup is retried.
  $pattern.Invoke()
}
# The exact previous run proved this hosted UIA bridge exposes only the
# Flutter window and FLUTTERVIEW, not its rendered controls. Use the real
# rendered Flutter semantics tap for app dialog actions. This is an installed
# Flutter semantics test, not external Windows accessibility certification.
# The candidate OS Setup wizard below still uses native UI automation.
function Find-AppLabel([string]$Name) {
  $p.Refresh()
  if($p.HasExited){throw 'Installed app exited during the rehearsal.'}
  if(!(Test-Path -LiteralPath $status)){return $false}
  try {
    $last=Get-Content -LiteralPath $status -Tail 1 | ConvertFrom-Json
    return @($last.tapLabels | Where-Object {$_ -ceq $Name}).Count -eq 1
  }catch{return $false}
}
function Click-App([string]$Name) {
  $null=Await { Find-AppLabel $Name } "rendered tap action $Name"
  $script:sequence++
  $seq=$script:sequence
  $request=Join-Path $actions "$seq.json"
  $reply=Join-Path $actions "$seq.reply"
  if((Test-Path -LiteralPath $request) -or (Test-Path -LiteralPath $reply)){
    throw 'Repeated UI command is not allowed.'
  }
  @{sequence=$seq;label=$Name} | ConvertTo-Json -Compress | Set-Content -LiteralPath "$request.tmp" -Encoding utf8NoBOM
  Move-Item -LiteralPath "$request.tmp" -Destination $request
  # Never repeat the command or call an updater service directly.
  $ack=Await {
    if(Test-Path -LiteralPath $reply){Get-Content -Raw -LiteralPath $reply | ConvertFrom-Json}
  } "rendered tap acknowledgement $Name"
  if($ack.sequence -ne $seq -or !$ack.ok -or $null -eq $ack.node){throw "Tap rejected: $($ack.reason)"}
  Write-Host "Installed Flutter semantics action #$seq node=$($ack.node): $Name"
}
# Inno's AppMutex gate can precede the wizard. A native dialog called
# "Setup" asks the user to close OCF before the ready page can exist.
# Restrict all interaction to newly created same-account candidate processes.
function Candidate-Processes {
  $stem=[IO.Path]::GetFileNameWithoutExtension($candidate)
  foreach($w in @(Get-CimInstance Win32_Process | Where-Object {
    $_.SessionId -eq $session -and $_.ProcessId -notin $beforeLaunch -and
    ($_.Name -ieq "$stem.exe" -or $_.Name -ieq "$stem.tmp" -or
      ($_.Name -like '*.tmp' -and $_.CommandLine -and
       $_.CommandLine.IndexOf($stagedPath,[StringComparison]::OrdinalIgnoreCase) -ge 0))
  })){
    $owner=Invoke-CimMethod -InputObject $w -MethodName GetOwnerSid
    if($owner.Sid -cne $ExpectedSid){continue}
    $process=Get-Process -Id $w.ProcessId -ErrorAction SilentlyContinue
    if($process -and !$process.HasExited){$process}
  }
}
function Find-MutexPrompt([Diagnostics.Process]$P) {
  $expected='Setup has detected that OCF Preview is currently running.'
  foreach($hwnd in [OcfFixtureWin]::Windows($P.MainWindowHandle,$P.Id)){
    try {
      $window=[Windows.Automation.AutomationElement]::FromHandle($hwnd)
      $nodes=$window.FindAll([Windows.Automation.TreeScope]::Subtree,[Windows.Automation.Condition]::TrueCondition)
      $names=@(for($i=0;$i -lt $nodes.Count;$i++){$nodes.Item($i).Current.Name})
      if(($names -join "`n").Contains($expected) -and ($names -join "`n").Contains('Please close all instances of it now')){
        $condition=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::NameProperty,'OK')
        $ok=$window.FindFirst([Windows.Automation.TreeScope]::Subtree,$condition)
        $invoke=$null
        if($ok -and $ok.Current.IsEnabled -and
           $ok.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$invoke)){return $ok}
      }
    }catch [Windows.Automation.ElementNotAvailableException]{}
  }
  return $null
}
# Observe all new processes and visible top-level windows in the disposable
# session, not only the anticipated Setup process name. Never act on these
# diagnostic observations and never print arbitrary command lines.
function Observe-Shell {
  foreach($w in @(Get-CimInstance Win32_Process -Filter "SessionId=$session" | Where-Object {$_.ProcessId -notin $beforeLaunch})){
    if($script:observedProcesses.ContainsKey($w.ProcessId)){continue}
    $script:observedProcesses[$w.ProcessId]=$true
    try{
      $sid=(Invoke-CimMethod -InputObject $w -MethodName GetOwnerSid).Sid
      $same=$sid -ceq $ExpectedSid
    }catch{$same='unknown'}
    Write-Host "Observed new process PID=$($w.ProcessId) parent=$($w.ParentProcessId) sameAccount=$same name=$($w.Name)"
  }
  foreach($hwnd in [OcfFixtureWin]::VisibleDesktopWindows()){
    $info=[OcfFixtureWin]::WindowInfo($hwnd)
    if(!$script:observedWindows.ContainsKey($info)){
      $script:observedWindows[$info]=$true
      Write-Host "Observed visible native window: $info"
    }
  }
}
function Report-CandidateProcesses {
  Observe-Shell
  if(Test-Path -LiteralPath $nativeTrace){
    Write-Host 'Native launcher trace:'
    Get-Content -LiteralPath $nativeTrace | Write-Host
  }else{Write-Host 'No native launcher trace was created.'}
  Write-Host "Reported Explorer owners in session:"
  foreach($shell in @(Get-CimInstance Win32_Process -Filter "SessionId=$session AND Name='explorer.exe'")){
    $owner=Invoke-CimMethod -InputObject $shell -MethodName GetOwnerSid
    Write-Host "Explorer PID=$($shell.ProcessId) sameAccount=$($owner.Sid -ceq $ExpectedSid)"
  }
  $found=@(Candidate-Processes)
  Write-Host "New same-account candidate processes: $($found.Count)"
  foreach($process in $found){
    $process.Refresh()
    Write-Host "Candidate PID=$($process.Id) session=$($process.SessionId) title=$($process.MainWindowTitle)"
    Report-Ui $process
  }
}
function NoExe {if(Test-Path -LiteralPath $stage){if(Get-ChildItem -LiteralPath $stage -Filter '*.exe' -Recurse){throw 'Unexpected staged installer.'}}}
function Assert-A {if([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).ProductVersion -cne '0.1.0-alpha.48001+48001'){throw 'Baseline changed before setup consent.'}}
$p=$null
try {
  # Baseline-only fixture preparation; candidate handoff is never silent.
  $prep=Start-Process -FilePath $base -ArgumentList @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') -Wait -PassThru
  if($prep.ExitCode -ne 0){throw 'Baseline install failed.'}
  Assert-A
  $marker=Get-Content -Raw -LiteralPath (Join-Path $loc 'ocf-install-channel.json') | ConvertFrom-Json
  if($marker.schema -ne 1 -or $marker.channel -cne 'github-install' -or $marker.platform -cne 'windows' -or $marker.scope -cne 'user' -or $marker.app_id -cne 'OCFProject.OCF.Windows.User'){throw 'Installed marker is not the standard per-user channel.'}
  Write-Host ('Installed marker: '+($marker | ConvertTo-Json -Compress))
  $null=New-Item -ItemType Directory -Force -Path $data
  'Synthetic practice data' | Set-Content -LiteralPath $sentinel
  $saved=(Get-FileHash -LiteralPath $sentinel).Hash
  'valid' | Set-Content -LiteralPath $mode
  $null=New-Item -ItemType Directory -Path $actions
  $p=Start-Process -FilePath $exe -WorkingDirectory $loc -PassThru
  try{
    $startup=Await {
      if(Test-Path -LiteralPath $status){
        try{Get-Content -LiteralPath $status -Tail 1 | ConvertFrom-Json}catch{}
      }
    } 'fixture initialized'
    Write-Host ('In-process admission: '+($startup | ConvertTo-Json -Compress))
    if(!$startup.admitted -or !$startup.mutex -or $startup.version -cne '0.1.0-alpha.48001'){throw 'Actual installed updater admission failed.'}
    $frame=Await {
      try{
        $last=Get-Content -LiteralPath $status -Tail 1 | ConvertFrom-Json
        if(@($last.tapLabels | Where-Object {$_ -ceq 'Check for Windows updates'}).Count -eq 1){return $last}
      }catch{}
    } 'actual About semantics contains update button' 20
    Write-Host ('Rendered update label: '+($frame.labels | ConvertTo-Json -Compress))
    Write-Host ([OcfFixtureWin]::DesktopInfo())
  }catch{throw}
  Click-App 'Check for Windows updates'
  $null=Await {Find-AppLabel 'Download setup'} 'actual About update dialog'
  Click-App 'Cancel'
  NoExe
  Assert-A
  'mismatch' | Set-Content -LiteralPath $mode
  Click-App 'Check for Windows updates'
  Click-App 'Download setup'
  $null=Await {Find-AppLabel 'GitHub'} 'rejected mismatch fallback'
  NoExe
  Assert-A
  Click-App 'Cancel'
  'valid' | Set-Content -LiteralPath $mode
  Click-App 'Check for Windows updates'
  Click-App 'Download setup'
  $null=Await {Find-AppLabel 'Open Windows setup'} 'verified setup prompt' 90
  $files=@(Get-ChildItem -LiteralPath $stage -Filter '*.exe' -Recurse)
  if($files.Count -ne 1 -or (Get-FileHash -LiteralPath $files[0].FullName).Hash -ne (Get-FileHash -LiteralPath $candidate).Hash){throw 'Staged payload differs.'}
  Click-App 'Cancel'
  $null=Await {!(Get-ChildItem -LiteralPath $stage -Filter '*.exe' -Recurse)} 'discard after cancellation'
  NoExe
  Assert-A
  Write-Host 'Verified actual installed About dialog cancellation and mismatch negative controls via Flutter semantics.'
  Click-App 'Check for Windows updates'
  Click-App 'Download setup'
  $null=Await {Find-AppLabel 'Open Windows setup'} 'verified setup prompt' 90
  $files=@(Get-ChildItem -LiteralPath $stage -Filter '*.exe' -Recurse)
  if($files.Count -ne 1 -or (Get-FileHash -LiteralPath $files[0].FullName).Hash -ne (Get-FileHash -LiteralPath $candidate).Hash){throw 'Staged payload differs before handoff.'}
  $stagedPath=$files[0].FullName
  $session=$p.SessionId
  $beforeLaunch=@(Get-CimInstance Win32_Process -Filter "SessionId=$session" | Select-Object -ExpandProperty ProcessId)
  Click-App 'Open Windows setup'
  # Both the initial AppMutex dialog and ready wizard are legitimate native
  # entry points. Security prompts are never dismissed or bypassed here.
  try {
    $entry=Await {
      Observe-Shell
      foreach($process in @(Candidate-Processes)){
        $process.Refresh()
        $mutexPrompt=Find-MutexPrompt $process
        if($mutexPrompt){return @{process=$process;mutexPrompt=$mutexPrompt}}
        if($process.MainWindowHandle -ne 0 -and $process.MainWindowTitle -eq 'Setup - OCF Preview'){
          return @{process=$process;mutexPrompt=$null}
        }
      }
    } 'native ShellExecuteEx opened AppMutex prompt or real Setup' 90
  }catch{Report-CandidateProcesses;throw}
  if(Test-Path -LiteralPath $nativeTrace){Get-Content -LiteralPath $nativeTrace | Write-Host}
  Assert-A
  Write-Host 'Native candidate dialog opened from actual app consent under same account/session.'
  if(!$p.CloseMainWindow() -or !$p.WaitForExit(15000)){throw 'Baseline did not close normally.'}
  if($entry.mutexPrompt){
    # The verified app is now closed normally. Accept only Inno's explicit
    # close-app request, not any unknown-publisher/security dialog.
    Write-Host 'Inno AppMutex close request verified; baseline exited normally.'
    $pattern=$null
    if(!$entry.mutexPrompt.TryGetCurrentPattern([Windows.Automation.InvokePattern]::Pattern,[ref]$pattern)){throw 'Mutex prompt OK is not invokable.'}
    $pattern.Invoke()
  }
  try {
    $setup=Await {
      Candidate-Processes | Where-Object {$_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -eq 'Setup - OCF Preview'} | Select-Object -First 1
    } 'real candidate wizard after normal app close' 45
  }catch{Report-CandidateProcesses;throw}
  Assert-A
  Write-Host 'Native installer wizard ready after explicit consent and normal close.'
  # Inno ready page. No silent flags or security-prompt bypass.
  if(Find $setup 'Next >'){Click $setup 'Next >'}
  Click $setup 'Install'
  Click $setup 'Finish'
  $null=Await {([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).ProductVersion -ceq '0.1.0-alpha.48002+48002')} 'candidate installed'
  if((Get-FileHash -LiteralPath $sentinel).Hash -ne $saved){throw 'Synthetic data changed.'}
  $new=Get-Process ocf_preview -ErrorAction SilentlyContinue | Where-Object {$_.SessionId -eq $session} | Select-Object -First 1
  if(!$new){$new=Start-Process -FilePath $exe -WorkingDirectory $loc -PassThru}
  $null=Await {$new.Refresh();$new.MainWindowHandle -ne 0} 'new ordinary main window'
  if(!$new.CloseMainWindow() -or !$new.WaitForExit(15000)){throw 'Candidate did not close normally.'}
  Write-Host 'Real same-account B installed, ordinary main opened, synthetic data hash preserved.'
} catch {
  if($p){Report-Ui $p}
  throw
} finally {
  if($p -and !$p.HasExited){$null=$p.CloseMainWindow()}
  # All state belongs to this disposable hosted account, not a user machine.
  # The host deletes the account after the test. Never force close an active installer.
}
