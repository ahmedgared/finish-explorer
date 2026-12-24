; Finish Explorer — a renamed build of Arke (AGPL-3.0, see NOTICE).
;
; One window, no wizard: every page is off, so Setup shows only its installing page while it
; works, then closes and starts the app. That page is laid out here ([Code]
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

{ Every page but the installing one is skipped here as well as in [Setup]: with no page before
  it, Inno would otherwise show its Ready page ("Click Install to continue") even with
  DisableReadyPage=yes. }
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
