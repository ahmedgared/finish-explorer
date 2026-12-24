; Finish Explorer — a renamed build of Arke (AGPL-3.0, see NOTICE). Installs the three programs
; next to each other (the app starts the other two by name from its own folder) and adds a Start
; menu entry. Build with Inno Setup 6.7.4 or later.
#define AppName "Finish Explorer"
#define AppVersion "0.15.0"
#define AppExe "FinishExplorer.exe"

[Setup]
AppId={{7C1E52A0-3B4D-4E7A-9F62-1B8D5C0A9E31}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppName}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=FinishExplorer-setup
SetupIconFile=..\crates\app\assets\brand\arke.ico
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
LicenseFile=..\LICENSE

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\dist\FinishExplorer\FinishExplorer.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\arke-indexd.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\arke-video-host.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\NOTICE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\THIRD_PARTY_NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\THIRD_PARTY_LICENSES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\FINISH-EXPLORER.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
; The AppUserModelID this build sets at run time (`crates/platform/src/windows/app_id.rs`), so a
; pinned shortcut is the same taskbar group as the running app, and never Arke's.
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"; AppUserModelID: "AhmedRabie.FinishExplorer"
Name: "{group}\{cm:UninstallProgram,{#AppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon; AppUserModelID: "AhmedRabie.FinishExplorer"

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
