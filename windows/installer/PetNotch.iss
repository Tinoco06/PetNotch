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
DisableProgramGroupPage=yes
; PetNotch closes itself when it is asked to, which also saves what is pending.
CloseApplications=no
WizardStyle=modern dynamic
SetupIconFile=..\assets\icons\petnotch.ico
WizardSmallImageFile=..\assets\branding\petnotch.png
UninstallDisplayIcon={app}\{#Name}.exe
Compression=lzma2/max
SolidCompression=yes
OutputDir={#Output}
OutputBaseFilename={#Name}-Setup-{#Architecture}

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[CustomMessages]
en.StartWithWindows=Start PetNotch when I sign in
es.StartWithWindows=Iniciar PetNotch al iniciar sesión
en.StillRunning=PetNotch is still open. Close it from its icon in the notification area and try again.
es.StillRunning=PetNotch sigue abierto. Ciérralo desde su icono del área de notificación e inténtalo de nuevo.
en.IsOlder=Version %1 is already installed, and it is newer than this one (%2). Do you want to go back?
es.IsOlder=Ya está instalada la versión %1, que es más reciente que esta (%2). ¿Quieres volver atrás?
en.IsDataFolder=PetNotch keeps your settings in that folder. Choose another one for the program.
es.IsDataFolder=PetNotch guarda tu configuración en esa carpeta. Elige otra para el programa.
en.DeleteData=Do you also want to delete your settings, your reminders, and the pets you have added?
es.DeleteData=¿Quieres borrar también tu configuración, tus recordatorios y las mascotas que has añadido?

[Tasks]
; An update leaves these as the user has them now.
Name: "startup"; Description: "{cm:StartWithWindows}"; Flags: unchecked; Check: IsFirstInstallation
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked; Check: IsFirstInstallation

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
Name: "{autodesktop}\{#Name}"; Filename: "{app}\{#Name}.exe"; Tasks: desktopicon

[Registry]
; The same value that the settings window writes, so it is removed even if it was turned on there.
Root: HKCU; Subkey: "{#RunKey}\Run"; ValueType: string; ValueName: "{#Name}"; ValueData: """{app}\{#Name}.exe"" --background"; Tasks: startup
Root: HKCU; Subkey: "{#RunKey}\Run"; ValueType: none; ValueName: "{#Name}"; Flags: uninsdeletevalue
Root: HKCU; Subkey: "{#RunKey}\Explorer\StartupApproved\Run"; ValueType: none; ValueName: "{#Name}"; Flags: uninsdeletevalue dontcreatekey

[Run]
Filename: "{app}\{#Name}.exe"; Description: "{cm:LaunchProgram,{#Name}}"; Flags: nowait postinstall skipifsilent

[Code]
function IsFirstInstallation: Boolean;
begin
  Result := not RegKeyExists(HKCU, '{#RunKey}\Uninstall\{{#Id}}_is1');
end;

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

{ Uninstalling the program must never take the settings with it. }
function ConfirmFolder: Boolean;
begin
  Result := CompareText(RemoveBackslashUnlessRoot(WizardDirValue), DataFolder) <> 0;
  if not Result then SuppressibleMsgBox(CustomMessage('IsDataFolder'), mbError, MB_OK, IDOK);
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  case CurPageID of
    wpSelectDir: Result := ConfirmFolder;
    wpReady: Result := ConfirmVersion;
  else
    Result := True;
  end;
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
