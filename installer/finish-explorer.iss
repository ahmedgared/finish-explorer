; Finish Explorer — a renamed build of Arke (AGPL-3.0, see NOTICE).
;
; One window, no wizard: every page is off, so Setup shows only its installing page while it
; works, then closes and starts the app. That page is laid out here ([Code]): the app icon and
; name and the three steps on the left, the icon inside a progress ring on the right, Cancel at
; the bottom. Inno Setup 6.7's own dark style does the window, the buttons and the title bar;
; nothing else is needed (no plugins, no native dependencies).
#define AppName "Finish Explorer"
#define AppVersion "0.16.8"
#define AppExe "FinishExplorer.exe"
; The uninstall entry's name under Uninstall\ (Inno Setup's AppId without its braces).
#define AppIdValue "7C1E52A0-3B4D-4E7A-9F62-1B8D5C0A9E31_is1"

[Setup]
AppId={{7C1E52A0-3B4D-4E7A-9F62-1B8D5C0A9E31}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppName}
VersionInfoVersion={#AppVersion}
; Always this user's own folder: an update replaces the program with no approval asked for, so
; the program can install it itself. {autopf} was the machine's folder on the builds before
; 0.16.8, which is why their updates needed an administrator and could fail without a word.
DefaultDirName={localappdata}\Programs\{#AppName}
; Never the folder an older build used: an all-users copy in Program Files cannot be written
; without approval, and reusing it would put the update back where it cannot go in.
UsePreviousAppDir=no
DefaultGroupName={#AppName}
; Per-user by default: no UAC, the app can update itself silently later, and nothing is written
; outside this user's profile.
PrivilegesRequired=lowest
; No way to run it elevated: an all-users copy is the thing being left behind, not the way in.
PrivilegesRequiredOverridesAllowed=
; A running copy is closed and replaced: without this the old exe kept running and the new
; build looked like it had not installed at all.
CloseApplications=force
RestartApplications=no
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

{ Every page but the installing one is skipped here as well as in the [Setup] section: with no
  page before it, Inno shows its Ready page ("Click Install to continue") even with
  DisableReadyPage=yes, which is what happened in 0.15.4. }
function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := (PageID <> wpPreparing) and (PageID <> wpInstalling);
end;

procedure LayoutPage();
var
  W, H, LeftW, RightCentre, RingSize, RingTop, StatusTop, DetailTop, GaugeTop, GaugeW,
  BlockH, I: Integer;
begin
  { The window is grown once so the design has room; it is never shrunk, so a small screen or a
    large DPI keeps Inno's own size and the layout below only uses what the page really has. }
  if WizardForm.ClientWidth < ScaleX(820) then
    WizardForm.ClientWidth := ScaleX(820);
  if WizardForm.ClientHeight < ScaleY(560) then
    WizardForm.ClientHeight := ScaleY(560);

  { The page area has to follow the window, or the extra room would stay empty. }
  if WizardForm.InstallingPage.Width < WizardForm.ClientWidth - ScaleX(40) then
  begin
    WizardForm.InstallingPage.Width := WizardForm.ClientWidth - ScaleX(20);
    WizardForm.InstallingPage.Height := WizardForm.ClientHeight - ScaleY(56);
  end;

  W := WizardForm.InstallingPage.Width;
  H := WizardForm.InstallingPage.Height;
  LeftW := ScaleX(250);

  { Left column: icon, name, then the three steps. }
  SmallIcon.SetBounds(ScaleX(32), ScaleY(44), ScaleX(26), ScaleY(26));
  BrandText.Left := ScaleX(68);
  BrandText.Top := ScaleY(48);
  for I := 0 to 2 do
  begin
    StepDot[I].SetBounds(ScaleX(32), ScaleY(150 + I * 40), ScaleX(10), ScaleX(10));
    StepText[I].Left := ScaleX(54);
    StepText[I].Top := ScaleY(144 + I * 40);
  end;

  { Right column: the ring, the two lines under it, then a real progress bar, all of it centred
    in the page so nothing ends up under Cancel or off the bottom edge. }
  RightCentre := LeftW + ((W - LeftW) div 2);
  RingSize := ScaleX(180);
  if RingSize > H - ScaleY(250) then
    RingSize := H - ScaleY(250);
  if RingSize < ScaleX(90) then
    RingSize := ScaleX(90);

  BlockH := RingSize + ScaleY(40) + StatusText.Height + ScaleY(10) +
    DetailText.Height + ScaleY(30) + ScaleY(8);
  RingTop := (H - BlockH) div 2;
  if RingTop < ScaleY(24) then
    RingTop := ScaleY(24);
  Ring.SetBounds(RightCentre - (RingSize div 2), RingTop, RingSize, RingSize);

  StatusTop := RingTop + RingSize + ScaleY(40);
  StatusText.Left := RightCentre - (StatusText.Width div 2);
  StatusText.Top := StatusTop;

  DetailTop := StatusTop + StatusText.Height + ScaleY(10);
  DetailText.Left := RightCentre - (DetailText.Width div 2);
  DetailText.Top := DetailTop;

  GaugeW := ScaleX(320);
  if GaugeW > W - LeftW - ScaleX(48) then
    GaugeW := W - LeftW - ScaleX(48);
  GaugeTop := DetailTop + DetailText.Height + ScaleY(30);
  if GaugeTop > H - ScaleY(48) then
    GaugeTop := H - ScaleY(48);
  WizardForm.ProgressGauge.Visible := True;
  WizardForm.ProgressGauge.SetBounds(RightCentre - (GaugeW div 2), GaugeTop, GaugeW, ScaleY(8));

  { Cancel stays the way out, bottom right, 16 px from the edges. }
  WizardForm.CancelButton.Left :=
    WizardForm.ClientWidth - WizardForm.CancelButton.Width - ScaleX(16);
  WizardForm.CancelButton.Top :=
    WizardForm.ClientHeight - WizardForm.CancelButton.Height - ScaleY(12);
end;

{ Stop a copy that is still running before Setup writes the files: a running exe cannot be
  replaced, which is how a new build once looked as if it had not installed. The indexer goes too,
  since it loads the same binaries. Best effort: a process that is not running is not an error. }
{ Where an older build installed the program for all users: its uninstaller, or '' when there
  is none. 0.15.x asked for an administrator and went into Program Files; 0.16.8 onwards is this
  user's own, so the old copy is what has to go. }
function OldAllUsersUninstaller(): String;
var
  Uninstaller: String;
begin
  Result := '';
  if RegQueryStringValue(HKLM,
       'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{#AppIdValue}',
       'UninstallString', Uninstaller) and (Uninstaller <> '') then
  begin
    Result := RemoveQuotes(Uninstaller);
    Exit;
  end;
  { A copy put there by hand, with no entry to find it by. }
  Uninstaller := ExpandConstant('{commonpf}\{#AppName}\unins000.exe');
  if FileExists(Uninstaller) then
    Result := Uninstaller;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
  Old: String;
begin
  { Without /T: an update starts this installer from inside the program, so the installer is one
    of that program's child processes, and /T would kill it along with the program before it had
    installed anything. That is what made the Update button do nothing. }
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM FinishExplorer.exe', '',
    SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM arke-indexd.exe /T', '',
    SW_HIDE, ewWaitUntilTerminated, ResultCode);
  { One install, not two. Removing the old all-users copy needs the approval only that removal
    asks for; a silent install (an update the program runs itself) never asks, so it is left to
    the user to remove. }
  Old := OldAllUsersUninstaller();
  if (Old <> '') and not WizardSilent then
  begin
    if MsgBox('An older copy of Finish Explorer is installed for all users, in Program Files.'
         + #13#10#13#10
         + 'This version installs for you alone, so it can update itself without asking for an'
         + ' administrator. Remove the old copy now? Windows will ask for approval.',
         mbConfirmation, MB_YESNO) = IDYES then
      ShellExec('runas', Old, '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '',
        SW_SHOW, ewWaitUntilTerminated, ResultCode);
  end;
  Result := '';
end;

procedure InitializeWizard();
var
  I: Integer;
begin
  { A failure here must never stop the installation: Inno's own page is still there under it. }
  try
    WizardForm.InstallingPage.Color := PageBg;
    WizardForm.PageNameLabel.Visible := False;
    WizardForm.PageDescriptionLabel.Visible := False;
    WizardForm.StatusLabel.Visible := False;
    WizardForm.FilenameLabel.Visible := False;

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
    SmallIcon.Bitmap.LoadFromFile(ExpandConstant('{tmp}\icon-small.bmp'));

    MakeLabel(BrandText, '{#AppName} {#AppVersion}', 9, False, ScaleX(68), ScaleY(48));
    BrandText.Font.Color := TextMid;

    for I := 0 to 2 do
    begin
      StepDot[I] := TBitmapImage.Create(WizardForm);
      StepDot[I].Parent := WizardForm.InstallingPage;
      StepDot[I].Stretch := True;
      StepDot[I].Bitmap.LoadFromFile(ExpandConstant('{tmp}\dot-off.bmp'));
      MakeLabel(StepText[I], StepNames[I], 10, False, ScaleX(54), ScaleY(144 + I * 40));
      StepText[I].Font.Color := TextDim;
    end;

    Ring := TBitmapImage.Create(WizardForm);
    Ring.Parent := WizardForm.InstallingPage;
    Ring.Stretch := True;
    Ring.Bitmap.LoadFromFile(ExpandConstant('{tmp}\ring-0.bmp'));

    MakeLabel(StatusText, 'Installing…', 15, True, 0, 0);
    StatusText.Font.Color := TextHi;

    MakeLabel(DetailText, StepNames[0] + ' — 0%', 9, False, 0, 0);
    DetailText.Font.Color := TextMid;

    LayoutPage();
  except
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpInstalling then
  begin
    { Setup shows its own labels and gauge when the page opens; the labels stay hidden, the
      gauge is moved into the layout. }
    WizardForm.PageNameLabel.Visible := False;
    WizardForm.PageDescriptionLabel.Visible := False;
    WizardForm.StatusLabel.Visible := False;
    WizardForm.FilenameLabel.Visible := False;
    WizardForm.BackButton.Visible := False;
    WizardForm.NextButton.Visible := False;
    try
      LayoutPage();
    except
    end;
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
