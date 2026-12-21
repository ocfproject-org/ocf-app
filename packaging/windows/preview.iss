#define Marker "ocf-install-channel.json"
[Setup]
AppId=OCFProject.OCF.Windows.User
AppName=OCF Preview
AppPublisher=Open Consciousness Functions
AppPublisherURL=https://ocfproject.org/
AppVersion={#VersionText}
VersionInfoVersion={#VersionTuple}
VersionInfoProductVersion={#VersionTuple}
VersionInfoProductTextVersion={#VersionText}
DefaultDirName={localappdata}\Programs\OCF
DisableDirPage=yes
UsePreviousAppDir=no
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
MinVersion=10.0.22000
OutputBaseFilename=ocf-preview_{#VersionText}_windows-x64-setup
Compression=lzma2
SolidCompression=yes
UninstallDisplayIcon={app}\ocf_preview.exe
AppMutex=Local\OCFProject.OCF.Windows.User.Update
SetupMutex=Local\OCFProject.OCF.Windows.User.SetupActive
CloseApplications=no
RestartApplications=no
SetupLogging=yes

[Files]
Source: "{#Payload}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{userprograms}\OCF Preview"; Filename: "{app}\ocf_preview.exe"; WorkingDir: "{app}"

[Run]
Filename: "{app}\ocf_preview.exe"; Description: "Launch OCF Preview"; Flags: nowait postinstall skipifsilent

[Code]
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  InstallRoot, OwnedRoot: String;
begin
  Result := '';
  InstallRoot := ExpandConstant('{app}');
  OwnedRoot := ExpandConstant('{localappdata}\Programs\OCF');
  if CompareText(InstallRoot, OwnedRoot) <> 0 then
    Result := 'Setup only installs to the standard per-user OCF folder.'
  else if DirExists(InstallRoot) and not FileExists(InstallRoot + '\{#Marker}') then
    Result := 'The OCF installation folder already exists and does not belong to Setup. Move the existing program folder before installing. Your app data is stored separately.';
end;
