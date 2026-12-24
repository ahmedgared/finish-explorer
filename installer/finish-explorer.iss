; Finish Explorer — a renamed build of Arke (AGPL-3.0, see NOTICE).
;
; One window, no wizard: the pages are all turned off, so Setup shows only the progress
; page while it installs, then closes (and starts the app). The look is a dark, full-bleed
; background with this build's icon and wordmark; Inno Setup 6.7 draws the dark style itself,
; no plugins, no native dependencies.
#define AppName "Finish Explorer"
#define AppVersion "0.15.4"
#define AppExe "FinishExplorer.exe"

[Setup]
AppId={{7C1E52A0-3B4D-4E7A-9F62-1B8D5C0A9E31}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppName}
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
; Per-user by default: no UAC, the app can update itself silently later, and nothing is
; written outside this user's profile.
PrivilegesRequired=lowest
DisableWelcomePage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
DisableFinishedPage=yes
DisableStartupPrompt=yes
ShowLanguageDialog=no
AllowNoIcons=yes
; The dark, full-bleed look: built-in dark style, this build's background image, and the
; icon in the corner. WizardImageFile is blank so no leftover page image can appear.
WizardStyle=modern dark includetitlebar hidebevels
WizardBackColor=#0E1013
WizardBackImageFile=assets\wizard-back.png
WizardImageFile=
WizardImageBackColor=#0E1013
WizardSmallImageFile=assets\wizard-small.png
WizardSmallImageBackColor=#0E1013
SetupIconFile=..\crates\app\assets\brand\arke.ico
UninstallDisplayIcon={app}\{#AppExe}
OutputDir=..\dist
OutputBaseFilename=FinishExplorer-setup
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; No license page: the license text ships as LICENSE.txt next to the program (AGPL-3.0).
LicenseFile=

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Messages]
; The few lines the one window shows. [name] is this build's name, [name/ver] its version.
SetupAppTitle={#AppName} {#AppVersion}
SetupWindowTitle={#AppName} {#AppVersion}
WelcomeLabel1=Installing {#AppName}
PreparingDesc=Getting things ready...
InstallingLabel=Installing {#AppName}...
StatusExtractFiles=Installing files...
StatusCreateIcons=Adding shortcuts...
StatusCreateRegistryEntries=Finishing up...
StatusRollback=Undoing the changes...
ButtonCancel=Cancel
ExitSetupTitle=Cancel the installation?
ExitSetupMessage={#AppName} is not installed yet. Cancel anyway?

[Files]
Source: "..\dist\FinishExplorer\FinishExplorer.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\arke-indexd.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\arke-video-host.exe"; DestDir: "{app}"; Flags: ignoreversion
; The license and notices ship as files next to the program: no acceptance page, but the
; text is there, and it is what AGPL-3.0 section 5 and the section 7 terms ask for.
Source: "..\dist\FinishExplorer\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\NOTICE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\THIRD_PARTY_NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\THIRD_PARTY_LICENSES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\FINISH-EXPLORER.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"; AppUserModelID: "AhmedRabie.FinishExplorer"
Name: "{group}\{cm:UninstallProgram,{#AppName}}"; Filename: "{uninstallexe}"

[Run]
; Starts the app once the files are in, then the window closes (DisableFinishedPage=yes).
; skipifsilent: a self-update installs without opening a window on the user.
Filename: "{app}\{#AppExe}"; Flags: nowait skipifsilent
