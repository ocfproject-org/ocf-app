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
Name: "{userprograms}\OCF Preview"; Filename: "{app}\ocf_preview.exe"; WorkingDir: "{app}"; AppUserModelID: "OCFProject.OCF.Windows.User.Reminders"; AppUserModelToastActivatorCLSID: "A592E120-3E69-4078-B87D-2BFD773FEA41"

; Installer-owned per-user notification identity only. No scheduler service,
; startup item, permission override or OS delivery setting is created.
[Registry]
Root: HKCU; Subkey: "Software\Classes\AppUserModelId\OCFProject.OCF.Windows.User.Reminders"; ValueType: string; ValueName: "DisplayName"; ValueData: "OCF Preview"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\AppUserModelId\OCFProject.OCF.Windows.User.Reminders"; ValueType: string; ValueName: "IconUri"; ValueData: "{app}\ocf_preview.exe"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\AppUserModelId\OCFProject.OCF.Windows.User.Reminders"; ValueType: string; ValueName: "CustomActivator"; ValueData: "{{A592E120-3E69-4078-B87D-2BFD773FEA41}"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Classes\CLSID\{{A592E120-3E69-4078-B87D-2BFD773FEA41}\LocalServer32"; ValueType: string; ValueData: """{app}\ocf_preview.exe"" --ocf-reminder-activated"; Flags: uninsdeletekey

[UninstallRun]
Filename: "{app}\ocf_preview.exe"; Parameters: "--ocf-reminders-uninstall"; RunOnceId: "OCFPracticeReminderCleanup"; Flags: waituntilterminated runhidden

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
