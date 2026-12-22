#Requires -Version 7.0
param([Parameter(Mandatory)][string]$Artifacts)
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
if($env:GITHUB_ACTIONS -cne 'true' -or $env:RUNNER_ENVIRONMENT -cne 'github-hosted' -or
   $env:GITHUB_REPOSITORY -cne 'ocfproject-org/ocf-app' -or $env:GITHUB_EVENT_NAME -cne 'push' -or
   $env:GITHUB_REF -cne 'refs/heads/test/windows-installed-update-20261222' -or $env:GITHUB_JOB -cne 'installed-update'){
  throw 'Dedicated ephemeral hosted rehearsal only.'
}
$id=[Guid]::NewGuid().ToString('N')
$root=Join-Path $env:PUBLIC "ocf-update-$id"
$account=$null
$child=$null
try{
  $null=New-Item -ItemType Directory -Path $root
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'windows-installed-update-qa.ps1') -Destination (Join-Path $root 'qa.ps1')
  foreach($n in @('48001','48002')){
    $name="ocf-preview_0.1.0-alpha.$($n)_windows-x64-setup.exe"
    Copy-Item -LiteralPath (Join-Path $Artifacts $name),(Join-Path $Artifacts "$name.sha256") -Destination $root
  }
  $name='ocf-preview_0.1.0-alpha.48002_windows-x64-setup.exe'
  $file=Join-Path $root $name
  $receipt=Join-Path $root "$name.sha256"
  $hash=(Get-FileHash -LiteralPath $file).Hash.ToLowerInvariant()
  if((Get-Content -Raw -LiteralPath $receipt).Trim() -cne "$hash  $name"){throw 'Setup receipt mismatch'}
  $url="https://github.com/ocfproject-org/ocf-app/releases/download/v0.1.0-alpha.48002/$name"
  $inventory=@(@{draft=$false;published_at='2026-12-22';tag_name='v0.1.0-alpha.48002';body='## Changes'+[Environment]::NewLine+'- Synthetic hosted installer rehearsal.';assets=@(
    @{name=$name;state='uploaded';browser_download_url=$url;size=(Get-Item -LiteralPath $file).Length;digest="sha256:$hash"},
    @{name="$name.sha256";state='uploaded';browser_download_url="$url.sha256";size=(Get-Item -LiteralPath $receipt).Length}
  )})
  ConvertTo-Json -InputObject $inventory -Depth 5 | Set-Content -LiteralPath (Join-Path $root 'inventory.json') -Encoding utf8NoBOM
  $bad=Join-Path $root 'mismatch.exe'
  Copy-Item -LiteralPath $file -Destination $bad
  $stream=[IO.File]::Open($bad,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite)
  try{$b=$stream.ReadByte();$stream.Position=0;$stream.WriteByte([byte]($b -bxor 1))}finally{$stream.Dispose()}
  $name='OCFQA'+$id.Substring(0,10)
  $pass=ConvertTo-SecureString ('Ocf!'+[Guid]::NewGuid().ToString('N')+'6x') -AsPlainText -Force
  $account=New-LocalUser -Name $name -Password $pass -Description 'OCF disposable installed updater rehearsal'
  $users=[Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
  if(!(Get-LocalGroupMember -SID $users | Where-Object SID -eq $account.SID)){Add-LocalGroupMember -SID $users -Member $account}
  $acl=Get-Acl -LiteralPath $root
  $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($account.SID,'ReadAndExecute','ContainerInherit,ObjectInherit','None','Allow'))
  Set-Acl -LiteralPath $root -AclObject $acl
  $creds=[PSCredential]::new("$env:COMPUTERNAME\$name",$pass)
  $argsLine='-NoLogo -NoProfile -NonInteractive -File "{0}\qa.ps1" -Root "{0}" -ExpectedSid {1}' -f $root,$account.SID.Value
  $stdout=Join-Path $root 'standard.log'
  $stderr=Join-Path $root 'standard.err'
  Write-Host "Host PID=$PID session=$((Get-Process -Id $PID).SessionId) userInteractive=$([Environment]::UserInteractive)"
  $child=Start-Process -FilePath (Join-Path $PSHOME 'pwsh.exe') -ArgumentList $argsLine -Credential $creds -LoadUserProfile -UseNewEnvironment -WorkingDirectory $root -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
  Write-Host "Standard child PID=$($child.Id) session=$($child.SessionId)"
  $finished=$child.WaitForExit(420000)
  Get-Content -LiteralPath $stdout,$stderr -ErrorAction SilentlyContinue | Write-Host
  if(!$finished){throw 'Hosted desktop interaction did not complete; no upgrade claim.'}
  if($child.ExitCode -ne 0){throw "Standard-user installed update rehearsal failed ($($child.ExitCode))."}
}finally{
  if($child -and !$child.HasExited){Stop-Process -Id $child.Id -Force}
  if($account){Remove-LocalUser -SID $account.SID}
  # This entire runner is discarded after the job; do not interrupt any active installer.
}
