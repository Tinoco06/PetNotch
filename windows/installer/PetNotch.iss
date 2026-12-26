; Installs PetNotch for the current user, without administrator rights.
; scripts\package.ps1 compiles it, and defines Version, Architecture, Source, and Output.

#define Name "PetNotch"
#define Repository "https://github.com/Tinoco06/PetNotch"
#define Id "C01C7334-A250-4956-BA0D-1F75E3F14130"
#define RunKey "Software\Microsoft\Windows\CurrentVersion"
#define Allowed Architecture == "arm64" ? "arm64" : "x64compatible"
#define NumericVersion Pos("-", Version) > 0 ? Copy(Version, 1, Pos("-", Version) - 1) : Version

[Setup]
AppId={{{#Id}}
AppName={#Name}
AppVersion={#Version}
AppVerName={#Name} {#Version}
AppPublisher=PetNotch contributors
AppPublisherURL={#Repository}
AppSupportURL={#Repository}/issues
AppUpdatesURL={#Repository}/releases
VersionInfoVersion={#NumericVersion}
PrivilegesRequired=lowest
MinVersion=10.0.19041
ArchitecturesAllowed={#Allowed}
ArchitecturesInstallIn64BitMode={#Allowed}
DefaultDirName={autopf}\{#Name}
; Opening it is enough: it asks nothing, and leaves PetNotch open. What can be chosen is in its settings.
ShowLanguageDialog=no
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableFinishedPage=yes
; PetNotch closes itself when it is asked to, which also saves what is pending.
CloseApplications=no
WizardStyle=modern dynamic
SetupIconFile=..\assets\icons\petnotch.ico
WizardSmallImageFile=..\assets\branding\petnotch.png
WizardSmallImageFileDynamicDark=..\assets\branding\petnotch.png
UninstallDisplayIcon={app}\{#Name}.exe
Compression=lzma2/max
SolidCompression=yes
OutputDir={#Output}
OutputBaseFilename={#Name}-Setup-{#Architecture}

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[CustomMessages]
en.StillRunning=PetNotch is still open. Close it from its icon in the notification area and try again.
es.StillRunning=PetNotch sigue abierto. Ciérralo desde su icono del área de notificación e inténtalo de nuevo.
en.IsOlder=Version %1 is already installed, and it is newer than this one (%2). Do you want to go back?
es.IsOlder=Ya está instalada la versión %1, que es más reciente que esta (%2). ¿Quieres volver atrás?
en.DeleteData=Do you also want to delete your settings, your reminders, and the pets you have added?
es.DeleteData=¿Quieres borrar también tu configuración, tus recordatorios y las mascotas que has añadido?

[InstallDelete]
; The pets of the previous version, because the new ones may have other files. Nothing else that is there is touched.
Type: filesandordirs; Name: "{app}\Pets\coco"
Type: filesandordirs; Name: "{app}\Pets\milo"
Type: filesandordirs; Name: "{app}\Pets\nori"
Type: filesandordirs; Name: "{app}\Pets\pipo"
Type: filesandordirs; Name: "{app}\Pets\tango"

[Files]
Source: "{#Source}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#Name}"; Filename: "{app}\{#Name}.exe"

[Registry]
; The settings window writes these, to start with Windows. Here they are only removed.
Root: HKCU; Subkey: "{#RunKey}\Run"; ValueType: none; ValueName: "{#Name}"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "{#RunKey}\Explorer\StartupApproved\Run"; ValueType: none; ValueName: "{#Name}"; Flags: uninsdeletevalue dontcreatekey

[Run]
Filename: "{app}\{#Name}.exe"; Flags: nowait skipifsilent

[Code]
{ Asks the copy that is running to close, and waits for it. }
function CloseProgram: Boolean;
var
  ResultCode: Integer;
begin
  Result := not FileExists(ExpandConstant('{app}\{#Name}.exe'))
    or Exec(ExpandConstant('{app}\{#Name}.exe'), '--quit', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

function ConfirmVersion: Boolean;
var
  Installed, Offered: Int64;
begin
  Result := not GetPackedVersion(ExpandConstant('{app}\{#Name}.exe'), Installed)
    or not StrToVersion('{#NumericVersion}.0', Offered)
    or (ComparePackedVersion(Installed, Offered) <= 0)
    or (SuppressibleMsgBox(FmtMessage(CustomMessage('IsOlder'), [VersionToStr(Installed), '{#Version}']), mbConfirmation, MB_YESNO, IDYES) = IDYES);
end;

function DataFolder: String;
begin
  Result := ExpandConstant('{localappdata}\{#Name}');
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := (CurPageID <> wpReady) or ConfirmVersion;
end;

{ Setup always stops at its last page before installing, even when that page is disabled. This presses its button. }
procedure CurPageChanged(CurPageID: Integer);
begin
  if (CurPageID = wpReady) and not WizardSilent then PostMessage(WizardForm.Handle, $0111 { WM_COMMAND }, 0, WizardForm.NextButton.Handle);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  if not CloseProgram then Result := CustomMessage('StillRunning');
end;

function InitializeUninstall: Boolean;
begin
  Result := CloseProgram;
  if not Result then SuppressibleMsgBox(CustomMessage('StillRunning'), mbError, MB_OK, IDOK);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if (CurUninstallStep = usPostUninstall) and DirExists(DataFolder)
    and (SuppressibleMsgBox(CustomMessage('DeleteData'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES) then
    DelTree(DataFolder, True, True, True);
end;
