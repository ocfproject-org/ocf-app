# SPDX-License-Identifier: Apache-2.0
#Requires -Version 5.1
# Draft held hosted test of the ordinary app entry. No installer, signing, upload,
# arbitrary desktop search, stored screen captures, or production authority.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Bundle,[Parameter(Mandatory)][string]$Work,
      [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{40}$')][string]$Source,[switch]$HeldPackage)
$ErrorActionPreference='Stop'
$ordinary=$false
if ($env:GITHUB_ACTIONS -cne 'true' -or $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or $env:RUNNER_OS -cne 'Windows') { throw 'Hosted held proof only' }
if ($HeldPackage) {
    if ($env:OCF_ORDINARY_GUIDED_REVIEW -ceq '1') {
        & python (Join-Path $PSScriptRoot '../guided-desktop-ordinary-review.py') scope --source $Source --platform windows
        if ($LASTEXITCODE -ne 0) { throw 'Exact ordinary guided runtime scope required' }
        $ordinary=$true
    }
    if (!$ordinary -and ($env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or $env:GITHUB_EVENT_NAME -cne 'pull_request' -or $env:GITHUB_JOB -cne 'windows-package' -or $env:GITHUB_RUN_ATTEMPT -cne '1' -or $env:REVIEWED_SOURCE -cne $Source -or $env:OCF_DESKTOP_GUIDED_HOST_PROOF)) { throw 'Exact hosted held package scope required' }
} elseif ($env:OCF_DESKTOP_GUIDED_HOST_PROOF -cne '1') { throw 'Hosted held native proof only' }
$base=(Get-Item -LiteralPath $env:RUNNER_TEMP).FullName.TrimEnd('\')+'\'
$workRoot=[IO.Path]::GetFullPath($Work); $bundleRoot=(Get-Item -LiteralPath $Bundle).FullName
if (!$workRoot.StartsWith($base,[StringComparison]::OrdinalIgnoreCase) -or (Test-Path -LiteralPath $workRoot)) { throw 'Fresh isolated work scope required' }
if (!$HeldPackage -and !$bundleRoot.StartsWith($base,[StringComparison]::OrdinalIgnoreCase)) { throw 'Fresh isolated native proof bundle required' }
$exe=Join-Path $bundleRoot 'ocf_preview.exe'; if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Exact ordinary runner missing' }
if ($HeldPackage) {
    if ($bundleRoot -cne (Join-Path $env:LOCALAPPDATA 'Programs\OCF')) { throw 'Expected exact held Setup installed path' }
    $summary=Get-Content -LiteralPath (Join-Path $bundleRoot 'data/ocf_guided/admission-summary.json') -Raw | ConvertFrom-Json
    if ($summary.kind -cne 'ocf-guided-candidate-bundle' -or $summary.distribution_authorized -ne $false -or $summary.source -cne $Source) { throw 'Expected exact held non-distributable candidate' }
}

foreach($p in @($bundleRoot,$exe)){ if ((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected reparse point' } }
New-Item -ItemType Directory -Path $workRoot | Out-Null
$local=Join-Path $workRoot 'local';$temp=Join-Path $workRoot 'temp';$roaming=Join-Path $workRoot 'roaming';$library=Join-Path $local 'OCF Preview';foreach($p in @($local,$temp,$roaming,$library)){New-Item -ItemType Directory -Path $p | Out-Null}
$result=Join-Path $workRoot 'ordinary-ui-result.json'
$r=[ordered]@{schema=1;kind='held-windows-main-guided-ui-only';source=$Source;phase='scope';terminal=$false;passed=$false;lastControl=$null;controlDiagnostic=$null;nativeActions=0;menuPointerActions=0;readFailures=0;lastReadHresult=0;errorKind=$null;errorType=$null;errorHresult=$null;errorLine=$null;scenes=@();coldAppearanceSaved=$false;coldPathsOptionObserved=$false;networkIsolated=$false;independentAudioPlaybackVerified=$false;packageBuilt=$false;productionAdmission=$false;distributionAuthorized=$false}
function Save-Checkpoint([string]$phase){$r.phase=$phase; $pending=$result+'.pending';$r|ConvertTo-Json -Depth 8 -Compress|Set-Content -LiteralPath $pending -Encoding UTF8;Move-Item -LiteralPath $pending -Destination $result -Force}
if ($HeldPackage) { $r.kind='held-windows-installed-guided-representative';$r.packageBuilt=$true }
Save-Checkpoint 'scope'
$meter=$null
if ($ordinary) { Add-Type -Path (Join-Path $PSScriptRoot windows-guided-silent-meter.cs); $r.silentVisualMonitor=$null }
Add-Type -AssemblyName Accessibility,System.Drawing
Add-Type -Path (Join-Path $PSScriptRoot windows-guided-owned-msaa.cs) -ReferencedAssemblies @('System.dll',[Accessibility.IAccessible].Assembly.Location)
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class OcfOwnedWindow {
 [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; public POINT(int x,int y){X=x;Y=y;} }
 [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hwnd,System.Text.StringBuilder s,int max);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd,out uint pid);
 [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hwnd,out RECT rect);
 [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hwnd,ref POINT p);
 [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(POINT p);
 [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr hwnd,uint flags);
 [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd,int cmd);
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
 public static bool Owns(IntPtr hwnd,int pid){uint p;GetWindowThreadProcessId(hwnd,out p);return p==(uint)pid;}
 public static bool OwnsPoint(IntPtr hwnd,int x,int y){return GetAncestor(WindowFromPoint(new POINT(x,y)),2)==hwnd;}
}
'@
# Physical MSAA bounding rectangles and screen coordinates use the same DPI scope.
if ([OcfOwnedWindow]::SetThreadDpiAwarenessContext([IntPtr](-4)) -eq [IntPtr]::Zero) { throw 'DPI-safe observation unavailable' }
$script:proc=$null;$script:window=[IntPtr]::Zero;$script:directReadReported=$false;$script:invalidNodeReported=$false
function Assert-Owner {if (!$script:proc -or $script:proc.HasExited -or ![OcfOwnedWindow]::Owns($script:window,$script:proc.Id) -or [OcfOwnedWindow]::GetForegroundWindow() -ne $script:window){throw 'Owned foreground window lost'}}
function Wait-Observed([scriptblock]$Probe,[int]$Seconds=25){$clock=[Diagnostics.Stopwatch]::StartNew();while($clock.Elapsed.TotalSeconds -lt $Seconds){$v=& $Probe;if($v){return $v};Start-Sleep -Milliseconds 180};throw 'Observation deadline'}
function Start-App { $i=New-Object Diagnostics.ProcessStartInfo; $i.FileName=$exe;$i.WorkingDirectory=$bundleRoot;$i.UseShellExecute=$false;$i.EnvironmentVariables['LOCALAPPDATA']=$local;$i.EnvironmentVariables['APPDATA']=$roaming;$i.EnvironmentVariables['TEMP']=$temp;$i.EnvironmentVariables['TMP']=$temp;$script:proc=[Diagnostics.Process]::Start($i);$script:window=Wait-Observed { $script:proc.Refresh();if($script:proc.HasExited){throw 'App exited'};if($script:proc.MainWindowHandle -ne [IntPtr]::Zero -and [OcfOwnedWindow]::Owns($script:proc.MainWindowHandle,$script:proc.Id)){return $script:proc.MainWindowHandle}} 45;[OcfOwnedWindow]::ShowWindow($script:window,3)|Out-Null;[OcfOwnedWindow]::SetForegroundWindow($script:window)|Out-Null;Wait-Observed { [OcfOwnedWindow]::GetForegroundWindow() -eq $script:window }|Out-Null;Assert-Owner }
function Stop-App {if($script:proc -and !$script:proc.HasExited){$script:proc.CloseMainWindow()|Out-Null;if(!$script:proc.WaitForExit(7000)){throw 'Ordinary runner did not close cleanly'}};$script:proc=$null;$script:window=[IntPtr]::Zero}
function Get-OwnedSnapshot {
 Assert-Owner
 $snapshot=[OcfOwnedMsaa]::Observe($script:window,$script:proc.Id)
 if($snapshot.ReadHresult -ne 0){$r.readFailures++;$r.lastReadHresult=$snapshot.ReadHresult;Save-Checkpoint $r.phase}
 if($snapshot.DirectChildRead -and !$script:directReadReported){Write-Host 'OCF_GUIDED_MSAA direct-child-complete';$script:directReadReported=$true}
 if($snapshot.InvalidNodeReads -gt 0 -and !$script:invalidNodeReported){Write-Host ('OCF_GUIDED_MSAA invalid-nonactionable-nodes '+$snapshot.InvalidNodeReads);$script:invalidNodeReported=$true}
 Assert-Owner
 return $snapshot
}
function Get-OwnedNodes { (Get-OwnedSnapshot).Nodes }
function Observe-Owned([string]$Caption){
 $r.lastControl=$Caption
 $snapshot=Get-OwnedSnapshot;$raw=@($snapshot.Nodes)
 $screen=[ordered]@{};foreach($name in @('OCF Preview','Play','Listen','Library','Create','Settings','Visual practice','Detailed 3D','3D unavailable on this device.')){$screen[$name]=@($raw|Where-Object{!$_.IsOffscreen -and [OcfOwnedMsaa]::MatchesCaption($_.Name,$name)}).Count}
 $builder=New-Object System.Text.StringBuilder 256;[OcfOwnedWindow]::GetWindowText($script:window,$builder,256)|Out-Null
 $exact=@($raw|Where-Object{!$_.IsOffscreen -and [OcfOwnedMsaa]::MatchesCaption($_.Name,$Caption)})
 $r.controlDiagnostic=[ordered]@{caption=$Caption;accessibilityApi='MSAA';ownedWindows=$snapshot.OwnedWindows;ownedNodes=$raw.Count;exactVisible=$exact.Count;exactEnabled=@($exact|Where-Object{$_.IsEnabled}).Count;ownedWindowTitleExact=($builder.ToString() -ceq 'OCF Preview');screen=$screen};Save-Checkpoint $r.phase
 return $exact
}
function Find-Exact([string]$Caption,[bool]$Enabled=$false){$nodes=@(Observe-Owned $Caption | Where-Object {!$Enabled -or $_.IsEnabled});if($nodes.Count -eq 1){return $nodes[0]};if($nodes.Count -gt 1){throw 'Ambiguous exact control'}}
function See([string]$Caption){Wait-Observed { $n=@(Observe-Owned $Caption);$n.Count -gt 0 }|Out-Null}
# A visible MSAA node can reappear during Flutter's route-pop animation
# before that route will accept another tap. Require a stable fresh target
# after the transition, never resend an action or accept stale COM nodes.
function Find-StableExact([string]$Caption){
 $first=Find-Exact $Caption $true;if(!$first){return}
 Start-Sleep -Milliseconds 450
 $fresh=Find-Exact $Caption $true;if(!$fresh){return}
 if($first.Name -ceq $fresh.Name -and $first.Left -eq $fresh.Left -and $first.Top -eq $fresh.Top -and $first.Width -eq $fresh.Width -and $first.Height -eq $fresh.Height){return $fresh}
}
function Invoke-Control([string]$Caption){$n=Wait-Observed { Find-StableExact $Caption };Assert-Owner;if(![OcfOwnedWindow]::OwnsPoint($script:window,([int]($n.Left+$n.Width/2)),([int]($n.Top+$n.Height/2)))){throw 'Unowned control point'};if($Caption -cin @('Learn Energy Bar Tool · Focus 10','Focus 15 → 21','Energy Conversion Box','Paths · Guided backgrounds','Detailed 3D style')){if($Caption -cin @('Learn Energy Bar Tool · Focus 10','Detailed 3D style')){$hit=$n.MenuHitKind();$tag=if($Caption -ceq 'Detailed 3D style'){'box-3d'}else{'energy-bar'};if($hit -cmatch '^(?:[0-9]{1,3}:(?:exact-child|exact-name|other-child|other-object|none)|unowned|invalid-role|lookup-error)$'){Write-Host ('OCF_GUIDED_MENU_HIT '+$tag+' '+$hit)}};if(!$n.ActivateMenuPointer()){throw 'Exact visible menu pointer action unavailable'};$r.menuPointerActions++}else{if(!$n.Activate()){throw 'Exact visible control has no supported native action'}};Assert-Owner;$r.nativeActions++;Save-Checkpoint $r.phase}
function Read-Clock { $nodes=@(Get-OwnedNodes | Where-Object { !$_.IsOffscreen -and $_.Name -cmatch '^[0-9]{1,2}:[0-9]{2} / [0-9]{1,2}:[0-9]{2}(?: · .+)?$' });if($nodes.Count -eq 1){return $nodes[0].Name} }
function See-Clock([string]$wanted){Wait-Observed { (Read-Clock) -ceq $wanted }|Out-Null}
function Sample-Viewport { $node=Wait-Observed { Find-Exact 'Detailed view. Escape returns to app controls.' };Assert-Owner;$rect=$node;$client=New-Object OcfOwnedWindow+RECT;$point=New-Object OcfOwnedWindow+POINT;if(![OcfOwnedWindow]::GetClientRect($script:window,[ref]$client) -or ![OcfOwnedWindow]::ClientToScreen($script:window,[ref]$point)){throw 'Owned client bounds unavailable'};if($rect.Width -lt 160 -or $rect.Height -lt 90 -or $rect.Left -lt $point.X -or $rect.Top -lt $point.Y -or $rect.Right -gt ($point.X+$client.R) -or $rect.Bottom -gt ($point.Y+$client.B)){throw 'Viewport bounds not in owned client'};$x=[int]($rect.Left+$rect.Width/5);$y=[int]($rect.Top+$rect.Height/5);$w=[int]($rect.Width*3/5);$h=[int]($rect.Height*3/5);foreach($corner in [OcfOwnedMsaa]::SamplePoints($x,$y,$w,$h)){if(![OcfOwnedWindow]::OwnsPoint($script:window,$corner.X,$corner.Y)){throw 'Unowned viewport point'}};$bmp=New-Object Drawing.Bitmap($w,$h);$g=[Drawing.Graphics]::FromImage($bmp);try{$g.CopyFromScreen($x,$y,0,0,$bmp.Size);Assert-Owner;for($j=0;$j -lt 36;$j++){for($i=0;$i -lt 64;$i++){$bmp.GetPixel([int]($i*($w-1)/63),[int]($j*($h-1)/35)).ToArgb()}}}finally{$g.Dispose();$bmp.Dispose()}}
function Witness([bool]$Moving){$a=@(Sample-Viewport);Wait-Observed { $b=@(Sample-Viewport);if($a.Count -ne 2304 -or $b.Count -ne 2304){throw 'Viewport sample count failed'};$lit=0;$varied=0;$changed=0;$bins=New-Object 'Collections.Generic.HashSet[int]';for($i=0;$i -lt $b.Count;$i++){$v=[Drawing.Color]::FromArgb($b[$i]);$prior=[Drawing.Color]::FromArgb($a[$i]);if([Math]::Max($v.R,[Math]::Max($v.G,$v.B)) -gt 8){$lit++};if($b[$i] -ne $b[0]){$varied++};if([Math]::Max([Math]::Abs($v.R-$prior.R),[Math]::Max([Math]::Abs($v.G-$prior.G),[Math]::Abs($v.B-$prior.B))) -gt 4){$changed++};[void]$bins.Add((($v.R -shr 4) -shl 8) -bor (($v.G -shr 4) -shl 4) -bor ($v.B -shr 4))};if($lit -gt 20 -and $varied -gt 20 -and $bins.Count -ge 8 -and (!$Moving -or $changed -gt 20)){return [ordered]@{samples=2304;lit=$lit;varied=$varied;distinct=$bins.Count;changed=$changed}}} 20 }
$seed=[ordered]@{pose='standing';field='rebal';expansion=1.0;chakra='all';system='off';labels=$true;overlay=$false;clockwise=$false;speed=1.0;tint='gold';quality='auto';region='all'};$appearance=Join-Path $library 'stillwater-appearance-v1.json';$seed|ConvertTo-Json -Compress|Set-Content -LiteralPath $appearance -Encoding Ascii
function Enter-Practice {
 # The window title is supplied by the actual owned runner; some Windows MSAA
 # providers omit the title from their control tree. This does not substitute
 # for the separately required visible Listen and Visual practice controls.
 Wait-Observed { $n=@(Observe-Owned 'OCF Preview'); ($n.Count -gt 0) -or $r.controlDiagnostic.ownedWindowTitleExact }|Out-Null
 See 'Listen';See 'Visual practice';Invoke-Control 'Visual practice';foreach($caption in @('Detailed 3D','Learn Energy Bar Tool · Focus 10','Focus 15 → 21','Energy Conversion Box','Paths · Guided backgrounds')){See $caption}
}
function Save-Appearance { $before=(Get-Item -LiteralPath $appearance).LastWriteTimeUtc;Invoke-Control 'Save appearance';Wait-Observed {if((Get-Item -LiteralPath $appearance).LastWriteTimeUtc -gt $before){$v=Get-Content -LiteralPath $appearance -Raw|ConvertFrom-Json;if($v.pose -cne 'standing' -or $v.tint -cne 'gold'){throw 'Saved settings differ'};return (Get-FileHash -LiteralPath $appearance -Algorithm SHA256).Hash}} }
try {
 Start-App;Save-Checkpoint 'home';Enter-Practice;if($ordinary){try{$meter=New-Object OcfGuidedSilentMeter}catch{$cause=$_.Exception.GetBaseException();if($cause -is [InvalidOperationException] -and $cause.Message -ceq 'No bounded actual render endpoints: 0'){$r.audioEndpointStatus='unavailable';Write-Host 'OCF_GUIDED_AUDIO_RUNTIME_PENDING actual render endpoints: 0'}else{throw}}};Save-Checkpoint 'stillwater';Invoke-Control 'Detailed 3D';See 'Detailed view. Escape returns to app controls.';$first=Save-Appearance;Invoke-Control 'Hide imagery';See 'Show imagery';Invoke-Control 'Show imagery';See 'Hide imagery';$r.scenes+=@([ordered]@{scene='stillwater';pixels=(Witness $false);actions=@('save-appearance','hide-show')});Save-Checkpoint $r.phase;Invoke-Control 'Back';See 'Visual practice'
 if (!$HeldPackage) {
 foreach($case in @(@('energy-bar','Learn Energy Bar Tool · Focus 10','Next','Restart'),@('trip','Focus 15 → 21','Next step','Reset'),@('box','Energy Conversion Box','Next step','Reset'))){Save-Checkpoint $case[0];Invoke-Control $case[1];if($case[0] -eq 'box'){Invoke-Control 'Detailed 3D style'};See 'Detailed view. Escape returns to app controls.';Invoke-Control 'Play';$pixels=Witness $true;Invoke-Control 'Pause';$before=Wait-Observed {Read-Clock};Invoke-Control $case[2];Wait-Observed {(Read-Clock) -and (Read-Clock) -cne $before}|Out-Null;Invoke-Control $case[3];Wait-Observed {(Read-Clock) -clike '0:00 / *'}|Out-Null;$r.scenes+=@([ordered]@{scene=$case[0];pixels=$pixels;actions=@('play-pause','next-reset')});Save-Checkpoint $r.phase;Invoke-Control 'Back';if($case[0] -eq 'box'){Invoke-Control 'Back'};See 'Visual practice'}
 }
 Save-Checkpoint 'paths';Invoke-Control 'Paths · Guided backgrounds';See 'Detailed view. Escape returns to app controls.';Invoke-Control 'Settings';Invoke-Control '5 Minutes';Invoke-Control 'Done';$paths=Join-Path $library 'labs-paths-v1.json';$pathsHash=Wait-Observed {if(Test-Path -LiteralPath $paths){$v=Get-Content -LiteralPath $paths -Raw|ConvertFrom-Json;if($v.schema -ceq 'ocf-paths-private-v1' -and $v.map.duration -eq 300){return (Get-FileHash -LiteralPath $paths -Algorithm SHA256).Hash}}};Invoke-Control 'Play visuals';$pixels=Witness $true;Invoke-Control 'Pause visuals';Invoke-Control 'Restart visuals';See-Clock '0:00 / 5:00';Invoke-Control 'Reset camera';$r.scenes+=@([ordered]@{scene='paths';pixels=$pixels;actions=@('change-duration','play-pause','restart','camera-reset')});Invoke-Control 'Back';Stop-App
 Save-Checkpoint 'cold-start';Start-App;Enter-Practice;Invoke-Control 'Detailed 3D';See 'Detailed view. Escape returns to app controls.';if((Save-Appearance) -cne $first){throw 'Cold appearance changed'};Witness $false|Out-Null;$r.coldAppearanceSaved=$true;Invoke-Control 'Back';Invoke-Control 'Paths · Guided backgrounds';See 'Detailed view. Escape returns to app controls.';See-Clock '0:00 / 5:00';if((Get-FileHash -LiteralPath $paths -Algorithm SHA256).Hash -cne $pathsHash){throw 'Cold paths settings changed'};Witness $false|Out-Null;$r.coldPathsOptionObserved=$true;Stop-App;if($ordinary -and $meter){$peak=$meter.StopAndVerify();$r.silentVisualMonitor=[ordered]@{samples=$meter.Samples;peak=$peak;actualRenderEndpoints=$true};$meter=$null};$r.passed=$true;$r.terminal=$true;Save-Checkpoint 'complete'
} catch { $baseError=$_.Exception.GetBaseException();$r.errorType=$baseError.GetType().Name;$r.errorHresult=$baseError.HResult;$r.errorLine=$_.InvocationInfo.ScriptLineNumber;$r.errorKind=switch -Exact ($_.Exception.Message){'Observation deadline'{'observation-deadline'};'Ambiguous exact control'{'ambiguous-control'};'Owned foreground window lost'{'owned-window-lost'};'Exact visible control has no supported native action'{'action-unavailable'};'Bounded owned tree exceeded'{'tree-bound'};'Owned client bounds unavailable'{'viewport-client-unavailable'};'Viewport bounds not in owned client'{'viewport-bounds'};'Unowned viewport point'{'viewport-unowned'};'Viewport sample count failed'{'viewport-count'};'Unowned control point'{'control-unowned'};'Exact visible menu pointer action unavailable'{'menu-pointer-unavailable'};default{'other'}};$r.terminal=$true;Save-Checkpoint $r.phase;if($baseError.Message -cmatch '^No bounded actual render endpoints: [0-9]{1,10}$' -or $baseError.Message -cin @('Invalid audio peak','Actual hosted render endpoint meter unavailable','Hosted visual-only endpoint silence not verified','Endpoint meter did not terminate')){Write-Host ('OCF_GUIDED_ENDPOINT_BOUNDED_REASON '+$baseError.Message)};Write-Host ('OCF_GUIDED_FAILURE phase={0} kind={1} type={2} hresult={3} line={4} actions={5} readFailures={6}' -f $r.phase,$r.errorKind,$r.errorType,$r.errorHresult,$r.errorLine,$r.nativeActions,$r.readFailures);throw 'Held ordinary Windows UI observation failed' } finally { if($meter){$meter.Dispose()}; if($script:proc -and !$script:proc.HasExited){$script:proc.Kill();$script:proc.WaitForExit(5000)|Out-Null} }
