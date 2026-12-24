; Finish Explorer — a renamed build of Arke (AGPL-3.0, see NOTICE).
;
; One window, no wizard: every page is off, so Setup shows only its installing page while it
; works, then closes and starts the app. That page is laid out here ([Code]): the app icon and
; name and the three steps on the left, the icon inside a progress ring on the right, Cancel at
; the bottom. Inno Setup 6.7's own dark style does the window, the buttons and the title bar;
; nothing else is needed (no plugins, no native dependencies).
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
; Per-user by default: no UAC, the app can update itself silently later, and nothing is written
; outside this user's profile.
PrivilegesRequired=lowest
DisableWelcomePage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
DisableFinishedPage=yes
DisableStartupPrompt=yes
ShowLanguageDialog=no
AllowNoIcons=yes
; The dark style draws the window, the buttons and the title bar; the page itself is flat dark
; (the script paints the layout on it).
WizardStyle=modern dark includetitlebar hidebevels
WizardBackColor=#0E1013
WizardImageFile=
WizardSmallImageFile=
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
SetupAppTitle={#AppName} {#AppVersion}
SetupWindowTitle={#AppName} {#AppVersion}
InstallingLabel=Installing {#AppName}...
ButtonCancel=Cancel
ExitSetupTitle=Cancel the installation?
ExitSetupMessage={#AppName} is not installed yet. Cancel anyway?

[Files]
Source: "..\dist\FinishExplorer\FinishExplorer.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\arke-indexd.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\arke-video-host.exe"; DestDir: "{app}"; Flags: ignoreversion
; The license and notices ship as files next to the program: no acceptance page, but the text is
; there, which is what AGPL-3.0 section 5 and the section 7 terms ask for.
Source: "..\dist\FinishExplorer\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\NOTICE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\THIRD_PARTY_NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\THIRD_PARTY_LICENSES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\dist\FinishExplorer\FINISH-EXPLORER.md"; DestDir: "{app}"; Flags: ignoreversion
; The ring frames and the small images the installing page draws ([Code]); kept out of the
; installed folder and unpacked to {tmp} when Setup starts.
Source: "assets\ring-0.bmp"; Flags: dontcopy
Source: "assets\ring-1.bmp"; Flags: dontcopy
Source: "assets\ring-2.bmp"; Flags: dontcopy
Source: "assets\ring-3.bmp"; Flags: dontcopy
Source: "assets\ring-4.bmp"; Flags: dontcopy
Source: "assets\ring-5.bmp"; Flags: dontcopy
Source: "assets\ring-6.bmp"; Flags: dontcopy
Source: "assets\ring-7.bmp"; Flags: dontcopy
Source: "assets\ring-8.bmp"; Flags: dontcopy
Source: "assets\ring-9.bmp"; Flags: dontcopy
Source: "assets\ring-10.bmp"; Flags: dontcopy
Source: "assets\dot-on.bmp"; Flags: dontcopy
Source: "assets\dot-off.bmp"; Flags: dontcopy
Source: "assets\icon-small.bmp"; Flags: dontcopy

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"; AppUserModelID: "AhmedRabie.FinishExplorer"
Name: "{group}\{cm:UninstallProgram,{#AppName}}"; Filename: "{uninstallexe}"

[Run]
; Starts the app once the files are in, then the window closes (DisableFinishedPage=yes).
; skipifsilent: a self-update installs without opening a window on the user.
Filename: "{app}\{#AppExe}"; Flags: nowait skipifsilent

[Code]
const
  PageBg  = $13100E;  { #0E1013 }
  TextHi  = $F8F4F2;  { #F2F4F8 }
  TextMid = $94867E;  { #7E8694 }
  TextDim = $695D56;  { #565D69 }

var
  SmallIcon, Ring: TBitmapImage;
  BrandText, StatusText, DetailText: TNewStaticText;
  StepDot: array[0..2] of TBitmapImage;
  StepText: array[0..2] of TNewStaticText;
  StepNames: array[0..2] of String;

procedure MakeLabel(var L: TNewStaticText; const Caption: String; Size: Integer;
  Bold: Boolean; Lft, Top: Integer);
begin
  L := TNewStaticText.Create(WizardForm);
  L.Parent := WizardForm.InstallingPage;
  L.Caption := Caption;
  L.Font.Size := Size;
  if Bold then
    L.Font.Style := [fsBold];
  L.AutoSize := True;
  L.Left := Lft;
  L.Top := Top;
end;

{ Which of the three steps the installation is in. The percentages are a guess at where Inno's
  own progress sits while it copies files, writes shortcuts and finishes; they only move the
  highlight, never the installation itself. }
function StepOf(Percent: Integer): Integer;
begin
  if Percent < 34 then
    Result := 0
  else if Percent < 80 then
    Result := 1
  else
    Result := 2;
end;

procedure ShowProgress(Percent: Integer);
var
  I, Index, Current: Integer;
begin
  Index := Percent div 10;
  if Index < 0 then
    Index := 0;
  if Index > 10 then
    Index := 10;
  try
    Ring.Bitmap.LoadFromFile(ExpandConstant('{tmp}\ring-' + IntToStr(Index) + '.bmp'));
  except
  end;
  Current := StepOf(Percent);
  for I := 0 to 2 do
  begin
    try
      if I = Current then
        StepDot[I].Bitmap.LoadFromFile(ExpandConstant('{tmp}\dot-on.bmp'))
      else
        StepDot[I].Bitmap.LoadFromFile(ExpandConstant('{tmp}\dot-off.bmp'));
    except
    end;
  end;
  try
    DetailText.Caption := StepNames[Current] + ' — ' + IntToStr(Percent) + '%';
  except
  end;
end;

procedure InitializeWizard();
var
  I, RightCentre: Integer;
begin
  { A failure here must never stop the installation: the page falls back to Inno's own. }
  try
    WizardForm.InstallingPage.Color := PageBg;
    WizardForm.PageNameLabel.Visible := False;
    WizardForm.PageDescriptionLabel.Visible := False;
    WizardForm.StatusLabel.Visible := False;
    WizardForm.FilenameLabel.Visible := False;
    WizardForm.ProgressGauge.Visible := False;

    StepNames[0] := 'Copying files';
    StepNames[1] := 'Registering';
    StepNames[2] := 'Finishing';

    for I := 0 to 10 do
      ExtractTemporaryFile('ring-' + IntToStr(I) + '.bmp');
    ExtractTemporaryFile('dot-on.bmp');
    ExtractTemporaryFile('dot-off.bmp');
    ExtractTemporaryFile('icon-small.bmp');

    SmallIcon := TBitmapImage.Create(WizardForm);
    SmallIcon.Parent := WizardForm.InstallingPage;
    SmallIcon.Stretch := True;
    SmallIcon.SetBounds(ScaleX(24), ScaleY(20), ScaleX(26), ScaleY(26));
    SmallIcon.Bitmap.LoadFromFile(ExpandConstant('{tmp}\icon-small.bmp'));

    MakeLabel(BrandText, '{#AppName} {#AppVersion}', 9, False, ScaleX(58), ScaleY(25));
    BrandText.Font.Color := TextMid;

    for I := 0 to 2 do
    begin
      StepDot[I] := TBitmapImage.Create(WizardForm);
      StepDot[I].Parent := WizardForm.InstallingPage;
      StepDot[I].Stretch := True;
      StepDot[I].SetBounds(ScaleX(24), ScaleY(132 + I * 38), ScaleX(10), ScaleY(10));
      StepDot[I].Bitmap.LoadFromFile(ExpandConstant('{tmp}\dot-off.bmp'));
      MakeLabel(StepText[I], StepNames[I], 10, False, ScaleX(46), ScaleY(126 + I * 38));
      StepText[I].Font.Color := TextDim;
    end;

    RightCentre := (ScaleX(230) + WizardForm.InstallingPage.Width) div 2;

    Ring := TBitmapImage.Create(WizardForm);
    Ring.Parent := WizardForm.InstallingPage;
    Ring.Stretch := True;
    Ring.SetBounds(RightCentre - ScaleX(95), ScaleY(56), ScaleX(190), ScaleY(190));
    Ring.Bitmap.LoadFromFile(ExpandConstant('{tmp}\ring-0.bmp'));

    MakeLabel(StatusText, 'Installing…', 15, True, 0, ScaleY(266));
    StatusText.Left := RightCentre - (StatusText.Width div 2);
    StatusText.Font.Color := TextHi;

    MakeLabel(DetailText, StepNames[0] + ' — 0%', 9, False, 0, ScaleY(302));
    DetailText.Left := RightCentre - (DetailText.Width div 2);
    DetailText.Font.Color := TextMid;
  except
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  { Setup shows its own labels and gauge when the page opens; they stay hidden. }
  if CurPageID = wpInstalling then
  begin
    WizardForm.PageNameLabel.Visible := False;
    WizardForm.PageDescriptionLabel.Visible := False;
    WizardForm.StatusLabel.Visible := False;
    WizardForm.FilenameLabel.Visible := False;
    WizardForm.ProgressGauge.Visible := False;
  end;
end;

procedure CurInstallProgressChanged(CurProgress, MaxProgress: Integer);
var
  Percent: Integer;
begin
  if MaxProgress > 0 then
    Percent := (CurProgress * 100) div MaxProgress
  else
    Percent := 0;
  try
    ShowProgress(Percent);
  except
  end;
end;
