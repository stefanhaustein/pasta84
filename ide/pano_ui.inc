{ ui.inc - Screen rendering and viewport scrolling for pano }

const
  MenuFile    = 'File|.N:New|^L:Open...|^O:Save|.A:Save As...|.?:About...|^X:Exit';
  MenuFileIde = 'File|.N:New|.T:New Sprite|^L:Open...|^O:Save|.A:Save As...|.?:About...|^X:Exit';
  MenuEdit    = 'Edit|^K:Cut Line|^U:Uncut|^D:Del Char|^W:Find/Repl|^N:Find Next';
  MenuGo   = 'Go|^G:Goto Line|^A:Begin Ln|^E:End Ln|^Y:Prev Page|^V:Next Page';
  MenuRun  = 'Run|^B:Build|^R:Run|.P:Parameters...|.S:Set Main...';

procedure SetEditorColors;
begin
  TextColor(LightYellow);
  TextBackground(Blue);
end;

procedure SetChromeColors;
begin
  TextColor(Black);
  TextBackground(Cyan);
end;

procedure SetBarColors;
begin
  TextColor(White);
  TextBackground(Black);
end;

procedure SetErrorColors;
begin
  TextColor(LightYellow);
  TextBackground(Red);
end;

function IntWidth(V: Integer): Integer;
var
  W: Integer;
begin
  if V < 0 then
  begin
    W := 2;
    V := -V;
  end
  else
    W := 1;
  while V >= 10 do
  begin
    V := V div 10;
    Inc(W);
  end;
  IntWidth := W;
end;

procedure WriteSpaces(Count: Integer);
var
  I: Integer;
begin
  for I := 1 to Count do
    Write(' ');
end;

function GetMenuDef(Idx: Integer): String;
begin
  case Idx of
    0: if HasIdeRunner then GetMenuDef := MenuFileIde else GetMenuDef := MenuFile;
    1: GetMenuDef := MenuEdit;
    2: GetMenuDef := MenuGo;
    3: GetMenuDef := MenuRun;
  else
    GetMenuDef := '';
  end;
end;

function ActiveMenuCount: Integer;
begin
  if HasIdeRunner then
    ActiveMenuCount := 4
  else
    ActiveMenuCount := 3;
end;

function StrTitleLen(var S: String): Integer;
var
  P, L: Integer;
begin
  L := Length(S);
  P := 1;
  while (P <= L) and (S[P] <> '|') do
    Inc(P);
  StrTitleLen := P - 1;
end;

function MenuTitleLen(Idx: Integer): Integer;
var
  S: String;
begin
  S := GetMenuDef(Idx);
  MenuTitleLen := StrTitleLen(S);
end;

{ Fill the header/menu bar across all ScrCols without calling ClrEol: on Agon with
  scroll protection, writing column 80 sets a pending newline that ClrEol's
  trailing space would execute onto row 2; the next GotoXY cancels it safely. }
function MenuBarWidth: Integer;
var
  I, W: Integer;
begin
  W := 0;
  for I := 0 to ActiveMenuCount - 1 do
    Inc(W, MenuTitleLen(I) + 2);
  MenuBarWidth := W;
end;

function MenuColX(Idx: Integer): Integer;
var
  I, X: Integer;
begin
  X := 1;
  for I := 0 to Idx - 1 do
    Inc(X, MenuTitleLen(I) + 2);
  MenuColX := X;
end;

function MenuAtCol(SX: Integer): Integer;
var
  I, X, W: Integer;
begin
  X := 1;
  for I := 0 to ActiveMenuCount - 1 do
  begin
    W := MenuTitleLen(I) + 2;
    if (SX >= X) and (SX < X + W) then
    begin
      MenuAtCol := I;
      Exit;
    end;
    Inc(X, W);
  end;
  MenuAtCol := -1;
end;

procedure WriteMenuTitle(Idx, ActiveMenu: Integer);
var
  S: String;
begin
  S := GetMenuDef(Idx);
  if Idx = ActiveMenu then
  begin
    SetBarColors;
    Write('[', Copy(S, 1, StrTitleLen(S)), ']');
  end
  else
  begin
    SetChromeColors;
    Write(' ', Copy(S, 1, StrTitleLen(S)), ' ');
  end;
end;

function BaseFileName(Name: TFileName): TFileName;
var
  I, Cut: Integer;
begin
  Cut := 0;
  for I := 1 to Length(Name) do
    if (Name[I] = '/') or (Name[I] = '\') or (Name[I] = ':') then
      Cut := I;
  if Cut > 0 then
    BaseFileName := Copy(Name, Cut + 1, Length(Name) - Cut)
  else
    BaseFileName := Name;
end;

procedure DrawHeaderBar(ActiveMenu: Integer);
var
  I, BarW, Gap, MaxRight: Integer;
  RightS: String;
begin
  if FileName <> '' then
    RightS := BaseFileName(FileName)
  else
    RightS := '[New]';
  if HasIdeRunner then
  begin
    if MainFile = '' then
      RightS := RightS + ' [-]'
    else if MainFile = FileName then
      RightS := RightS + ' [=]'
    else
      RightS := RightS + ' [' + BaseFileName(MainFile) + ']';
  end;
  if Modified then
    RightS := '* ' + RightS;

  if HasHybridUi then
  begin
    if HasIdeRunner then
      Write(#27']2;Dolce -- ', RightS, #27'\')
    else
      Write(#27']2;Pano -- ', RightS, #27'\');
    Exit;
  end;

  BarW := MenuBarWidth;
  GotoXY(1, 1);
  for I := 0 to ActiveMenuCount - 1 do
    WriteMenuTitle(I, ActiveMenu);
  SetChromeColors;

  MaxRight := ScrCols - BarW - 6;
  if MaxRight < 0 then MaxRight := 0;
  if Length(RightS) > MaxRight then
    RightS := Copy(RightS, 1, MaxRight);

  if (Length(RightS) > 0) and (ScrCols - BarW >= Length(RightS) + 6) then
  begin
    Gap := ScrCols - BarW - 5 - Length(RightS);
    WriteSpaces(Gap);
    Write(RightS, ' ');
  end
  else if ScrCols > BarW + 4 then
    WriteSpaces(ScrCols - BarW - 4);
  if ScrCols >= BarW + 4 then
    Write('[^Y]');
  SetBarColors;
end;

procedure DrawHeader;
begin
  DrawHeaderBar(-1);
end;

procedure RegisterHostMenus;
var
  I: Integer;
begin
  if not HasHybridUi then Exit;
  Write(#27']777;C'#27'\');
  for I := 0 to ActiveMenuCount - 1 do
    Write(#27']777;M|', GetMenuDef(I), #27'\');
end;

procedure ClearHostMenus;
begin
  if not HasHybridUi then Exit;
  Write(#27']777;C'#27'\'#27']2;'#27'\');
end;

procedure SetHostModal(On: Boolean);
begin
  if not HasHybridUi then Exit;
  if On then
    Write(#27']777;L1'#27'\')
  else
    Write(#27']777;L0'#27'\');
end;

procedure DrawStatus;
var
  RightWidth, LeftLen, MaxLeftLen, Gap, SuffixLen: Integer;
begin
  if HasHybridUi then
  begin
    Write(#27']777;S', StatusMsg, #9, CurRow, ':', CurCol, '/', TotalLines, #27'\');
    LastRightWidth := 1;
    HdrPosDirty := False;
    Exit;
  end;
  SuffixLen := 5;
  RightWidth := IntWidth(CurRow) + 1 + IntWidth(CurCol) + 1 + IntWidth(TotalLines);
  LeftLen := Length(StatusMsg);
  MaxLeftLen := VisCols - 2 - SuffixLen - RightWidth;
  if MaxLeftLen < 0 then MaxLeftLen := 0;
  if LeftLen > MaxLeftLen then
    LeftLen := MaxLeftLen;

  Gap := VisCols - 1 - SuffixLen - LeftLen - RightWidth;
  if Gap < 1 then Gap := 1;

  GotoXY(1, StatusRow);
  if StatusError then
    SetErrorColors
  else
    SetChromeColors;
  if VisCols >= 1 + SuffixLen + RightWidth then
  begin
    Write(' ');
    if Length(StatusMsg) > LeftLen then
      Write(Copy(StatusMsg, 1, LeftLen))
    else
      Write(StatusMsg);
    WriteSpaces(Gap);
    Write(CurRow, ':', CurCol, '/', TotalLines);
    if not HasHybridUi then
      Write(' [vV]');
  end
  else if Length(StatusMsg) > VisCols then
    Write(Copy(StatusMsg, 1, VisCols))
  else
    Write(StatusMsg);
  ClrEol;
  LastRightWidth := RightWidth;
  HdrPosDirty := False;
end;

procedure DrawStatusPos;
var
  RightWidth, Span, SuffixLen: Integer;
begin
  if HasHybridUi then
  begin
    DrawStatus;
    Exit;
  end;
  SuffixLen := 5;
  if (LastRightWidth <= 0) or (VisCols < 1 + SuffixLen + LastRightWidth) then
  begin
    DrawStatus;
    Exit;
  end;
  RightWidth := IntWidth(CurRow) + 1 + IntWidth(CurCol) + 1 + IntWidth(TotalLines);
  Span := RightWidth;
  if LastRightWidth > Span then
    Span := LastRightWidth;
  if 2 + SuffixLen + Length(StatusMsg) + Span > VisCols then
  begin
    DrawStatus;
    Exit;
  end;
  GotoXY(VisCols + 1 - SuffixLen - Span, StatusRow);
  if StatusError then
    SetErrorColors
  else
    SetChromeColors;
  WriteSpaces(Span - RightWidth);
  Write(CurRow, ':', CurCol, '/', TotalLines);
  if not HasHybridUi then
    Write(' [vV]');
  LastRightWidth := RightWidth;
  HdrPosDirty := False;
end;

procedure WriteSlice(var S: String);
var
  EndCol: Integer;
begin
  if ColOffset < Length(S) then
  begin
    EndCol := ColOffset + VisCols;
    if EndCol > Length(S) then
      EndCol := Length(S);
    Write(Copy(S, ColOffset + 1, EndCol - ColOffset));
  end;
end;

procedure DrawViewportRow(ScreenRow, FileRow: Integer);
begin
  GotoXY(1, ScreenRow);
  if (ErrorRow > 0) and (FileRow = ErrorRow) then
    SetErrorColors
  else
    SetEditorColors;
  if FileRow = CurRow then
    WriteSlice(CurLine)
  else if (FileRow >= 1) and (FileRow <= TotalLines) and (Lines <> nil) and (Lines^[FileRow] <> nil) then
    WriteSlice(Lines^[FileRow]^);
  ClrEol;
end;

procedure DrawViewportFrom(FromRow: Integer);
var
  I, ViewBot: Integer;
begin
  if FromRow < ViewTop then FromRow := ViewTop;
  ViewBot := ViewTop + ViewRows - 1;
  for I := FromRow to ViewBot do
    DrawViewportRow(I, TopLine + (I - ViewTop));
end;

procedure DrawViewport;
begin
  DrawViewportFrom(ViewTop);
end;

procedure PlaceCursor;
var
  ScrX, ScrY: Integer;
begin
  ScrY := ViewTop + (CurRow - TopLine);
  ScrX := CurCol - ColOffset;
  if ScrX < 1 then ScrX := 1;
  if ScrX > ScrCols then ScrX := ScrCols;
  if ScrY < ViewTop then ScrY := ViewTop;
  if ScrY > ViewTop + ViewRows - 1 then ScrY := ViewTop + ViewRows - 1;
  GotoXY(ScrX, ScrY);
end;

procedure DrawAll;
begin
  CursorOff;
  DrawHeader;
  DrawViewport;
  DrawStatus;
  SetEditorColors;
  PlaceCursor;
  CursorOn;
end;

function RunDropdown(MenuIdx: Integer; var NavEv, NavMenu: Integer): Integer;
const
  MaxMenuItems = 8;
var
  Starts, Lens, Evs: array[0..7] of Integer;
  Keys: array[0..7] of Char;
  MenuDef: String;
  X, Count, MaxW, NeedW, I, P, L, BoxW, Sel, OldSel, Ev, Res, SX, SY, MIdx: Integer;
  Ch, UpCh, ModCh, KeyCh: Char;
  MEv: TMouseEvent;

  procedure DrawItem(Idx: Integer; Selected: Boolean);
  var
    LCh, RCh: Char;
  begin
    if ViewTop + Idx > ViewTop + ViewRows - 1 then Exit;
    GotoXY(X, ViewTop + Idx);
    if Selected then
    begin
      SetBarColors;
      LCh := '[';
      RCh := ']';
    end
    else
    begin
      SetChromeColors;
      LCh := ' ';
      RCh := ' ';
    end;
    Write(LCh, Copy(MenuDef, Starts[Idx], Lens[Idx]));
    if Keys[Idx] <> #0 then
    begin
      WriteSpaces(MaxW - Lens[Idx] - 4);
      Write('(^', Keys[Idx], ')', RCh);
    end
    else
    begin
      WriteSpaces(MaxW - Lens[Idx]);
      Write(RCh);
    end;
  end;

begin
  MenuDef := GetMenuDef(MenuIdx);
  X := MenuColX(MenuIdx);
  Count := 0;
  MaxW := 0;
  L := Length(MenuDef);
  P := StrTitleLen(MenuDef) + 2;
  while (P + 2 <= L) and (Count < MaxMenuItems) do
  begin
    ModCh := MenuDef[P];
    KeyCh := MenuDef[P + 1];
    if ModCh = '^' then
      Keys[Count] := KeyCh
    else
      Keys[Count] := #0;
    Evs[Count] := DecodeMenuAction(ModCh, KeyCh);
    Starts[Count] := P + 3;
    P := P + 3;
    while (P <= L) and (MenuDef[P] <> '|') do
      Inc(P);
    Lens[Count] := P - Starts[Count];
    if ModCh = '^' then
      NeedW := Lens[Count] + 5
    else
      NeedW := Lens[Count] + 4;
    if NeedW > MaxW then
      MaxW := NeedW;
    Inc(Count);
    Inc(P);
  end;

  if Count = 0 then
  begin
    NavEv := evNone;
    RunDropdown := evNone;
    Exit;
  end;

  BoxW := MaxW + 2;
  if X + BoxW - 1 > VisCols then
    X := VisCols - BoxW + 1;
  if X < 1 then X := 1;

  Sel := 0;
  for I := 0 to Count - 1 do
    DrawItem(I, I = Sel);

  NavEv := evNone;
  Res := evNone;
  while True do
  begin
    Ev := ReadKeyEvent(Ch);
    if Ev = evUp then
    begin
      OldSel := Sel;
      Sel := (Sel + Count - 1) mod Count;
      DrawItem(OldSel, False);
      DrawItem(Sel, True);
    end
    else if Ev = evDown then
    begin
      OldSel := Sel;
      Sel := (Sel + 1) mod Count;
      DrawItem(OldSel, False);
      DrawItem(Sel, True);
    end
    else if (Ev = evLeft) or (Ev = evRight) then
    begin
      NavEv := Ev;
      Break;
    end
    else if Ev = evEnter then
    begin
      Res := Evs[Sel];
      Break;
    end
    else if (Ev = evEsc) or (Ev = evCancel) then
      Break
    else if Ev = evChar then
    begin
      UpCh := UpCase(Ch);
      for I := 0 to Count - 1 do
        if (Lens[I] > 0) and (UpCase(MenuDef[Starts[I]]) = UpCh) then
        begin
          Res := Evs[I];
          Break;
        end;
      if Res <> evNone then Break;
    end
    else if Ev = evMouse then
    begin
      GetMouseEvent(MEv);
      if (MEv.Action = MouseActionDown) and ((MEv.Buttons and MouseLeftButton) <> 0) then
      begin
        SX := MEv.X + 1;
        SY := MEv.Y + 1;
        if SY = 1 then
        begin
          MIdx := MenuAtCol(SX);
          if MIdx >= 0 then
          begin
            NavMenu := MIdx;
            NavEv := evMouse;
            Break;
          end;
        end
        else if (SY >= ViewTop) and (SY <= ViewTop + Count - 1) and (SX >= X) and (SX <= X + BoxW - 1) then
        begin
          Res := Evs[SY - ViewTop];
          Break;
        end
        else
          Break;
      end;
    end
    else if Ev <> evNone then
    begin
      Res := Ev;
      Break;
    end;
  end;

  for I := 0 to Count - 1 do
    if ViewTop + I <= ViewTop + ViewRows - 1 then
      DrawViewportRow(ViewTop + I, TopLine + I);
  RunDropdown := Res;
end;

function RunMenu(StartMenu: Integer): Integer;
var
  Active, MenuCount, Ev, NavEv, NavMenu: Integer;
begin
  CursorOff;
  MenuCount := ActiveMenuCount;
  Active := StartMenu;
  if (Active < 0) or (Active >= MenuCount) then
    Active := 0;

  repeat
    DrawHeaderBar(Active);
    NavMenu := Active;
    Ev := RunDropdown(Active, NavEv, NavMenu);
    if NavEv = evLeft then
      Active := (Active + MenuCount - 1) mod MenuCount
    else if NavEv = evRight then
      Active := (Active + 1) mod MenuCount
    else if NavEv = evMouse then
      Active := NavMenu;
  until NavEv = evNone;

  DrawHeader;
  SetEditorColors;
  PlaceCursor;
  CursorOn;
  RunMenu := Ev;
end;

procedure DrawBox(var W, H: Integer; Title: String; var X, Y: Integer);
var
  I, PadL: Integer;
begin
  if W > VisCols then W := VisCols;
  if W < 4 then W := 4;
  if H > ViewRows then H := ViewRows;
  if H < 2 then H := 2;
  X := 1 + (VisCols - W) div 2;
  Y := ViewTop + (ViewRows - H) div 2;
  if X < 1 then X := 1;
  if Y < ViewTop then Y := ViewTop;

  CursorOff;
  for I := 0 to H - 1 do
  begin
    GotoXY(X, Y + I);
    if I = 0 then
    begin
      SetBarColors;
      if Length(Title) + 2 > W then
      begin
        Write(' ', Copy(Title, 1, W - 2), ' ');
      end
      else
      begin
        PadL := (W - Length(Title)) div 2;
        WriteSpaces(PadL);
        Write(Title);
        WriteSpaces(W - PadL - Length(Title));
      end;
    end
    else
    begin
      SetChromeColors;
      WriteSpaces(W);
    end;
  end;
end;

procedure RestoreBox(Y, H: Integer);
var
  I: Integer;
begin
  SetHostModal(False);
  for I := 0 to H - 1 do
    if Y + I <= ViewTop + ViewRows - 1 then
      DrawViewportRow(Y + I, TopLine + (Y - ViewTop) + I);
end;

procedure ShowBusyBox(Title, Msg: String; var OutY, OutH: Integer);
var
  W, X, PadL: Integer;
begin
  W := Length(Msg) + 6;
  if W < 28 then W := 28;
  OutH := 4;
  DrawBox(W, OutH, Title, X, OutY);
  if Length(Msg) > W - 4 then
    Msg := Copy(Msg, 1, W - 4);
  PadL := (W - Length(Msg)) div 2;
  GotoXY(X + PadL, OutY + 2);
  SetChromeColors;
  Write(Msg);
  if KeyPressed then ;
end;

function DialogButtonsX(X, W: Integer; OkBtn, AltBtn: String): Integer;
var
  BX: Integer;
begin
  BX := X + W - 13 - Length(OkBtn);
  if AltBtn <> '' then
    BX := BX - 4 - Length(AltBtn);
  if BX < X + 2 then BX := X + 2;
  DialogButtonsX := BX;
end;

procedure WriteDialogButton(LabelText: String; Active: Boolean);
begin
  if Active then
  begin
    SetBarColors;
    Write('[', LabelText, ']');
  end
  else
  begin
    SetChromeColors;
    Write(' ', LabelText, ' ');
  end;
end;

procedure DrawDialogButtons(X, BY, W, Btn, BtnCount: Integer; OkBtn, AltBtn: String);
begin
  GotoXY(DialogButtonsX(X, W, OkBtn, AltBtn), BY);
  WriteDialogButton('Cancel', Btn = BtnCount - 1);
  SetChromeColors;
  Write('  ');
  if AltBtn <> '' then
  begin
    WriteDialogButton(AltBtn, Btn = 1);
    SetChromeColors;
    Write('  ');
  end;
  WriteDialogButton(OkBtn, Btn = 0);
  SetChromeColors;
end;

function HitDialogButtons(SX, X, W: Integer; OkBtn, AltBtn: String): Integer;
var
  BX1, BX2: Integer;
begin
  HitDialogButtons := -1;
  BX1 := DialogButtonsX(X, W, OkBtn, AltBtn);
  if (SX >= BX1) and (SX <= BX1 + 7) then
  begin
    HitDialogButtons := 0;
    Exit;
  end;
  BX2 := BX1 + 10;
  if AltBtn <> '' then
  begin
    if (SX >= BX2) and (SX < BX2 + Length(AltBtn) + 2) then
    begin
      HitDialogButtons := 2;
      Exit;
    end;
    BX2 := BX2 + Length(AltBtn) + 4;
  end;
  if (SX >= BX2) and (SX <= BX2 + Length(OkBtn) + 1) then
    HitDialogButtons := 1;
end;

function ConfirmBox(Title, Msg: String): Integer;
var
  W, H, X, Y, Sel, PadL, Ev, Res, Hit: Integer;
  Ch, UpCh: Char;
  MEv: TMouseEvent;
begin
  SetHostModal(True);
  W := Length(Msg) + 4;
  if W < 30 then W := 30;
  H := 6;
  DrawBox(W, H, Title, X, Y);

  if Length(Msg) > W - 2 then
    Msg := Copy(Msg, 1, W - 2);
  PadL := (W - Length(Msg)) div 2;
  GotoXY(X + PadL, Y + 2);
  SetChromeColors;
  Write(Msg);

  Sel := 0;
  DrawDialogButtons(X, Y + H - 2, W, Sel, 3, 'Yes', 'No');
  Res := -1;
  while True do
  begin
    Ev := ReadKeyEvent(Ch);
    if (Ev = evLeft) then
    begin
      Sel := (Sel + 1) mod 3;
      DrawDialogButtons(X, Y + H - 2, W, Sel, 3, 'Yes', 'No');
    end
    else if (Ev = evRight) or (Ev = evTab) then
    begin
      Sel := (Sel + 2) mod 3;
      DrawDialogButtons(X, Y + H - 2, W, Sel, 3, 'Yes', 'No');
    end
    else if Ev = evEnter then
    begin
      if Sel = 0 then Res := 1
      else if Sel = 1 then Res := 0
      else Res := -1;
      Break;
    end
    else if (Ev = evEsc) or (Ev = evCancel) then
    begin
      Res := -1;
      Break;
    end
    else if Ev = evChar then
    begin
      UpCh := UpCase(Ch);
      if UpCh = 'Y' then begin Res := 1; Break; end
      else if UpCh = 'N' then begin Res := 0; Break; end
      else if UpCh = 'C' then begin Res := -1; Break; end;
    end
    else if Ev = evMouse then
    begin
      GetMouseEvent(MEv);
      if (MEv.Action = MouseActionDown) and ((MEv.Buttons and MouseLeftButton) <> 0) then
      begin
        if (MEv.Y + 1) = Y + H - 2 then
        begin
          Hit := HitDialogButtons(MEv.X + 1, X, W, 'Yes', 'No');
          if Hit = 0 then begin Res := -1; Break; end
          else if Hit = 2 then begin Res := 0; Break; end
          else if Hit = 1 then begin Res := 1; Break; end;
        end;
      end;
    end;
  end;

  RestoreBox(Y, H);
  SetEditorColors;
  PlaceCursor;
  CursorOn;
  ConfirmBox := Res;
end;

procedure WriteCenteredBoxLine(X, Y, W: Integer; Msg: String);
var
  PadL: Integer;
begin
  if Length(Msg) > W - 2 then
    Msg := Copy(Msg, 1, W - 2);
  PadL := (W - Length(Msg)) div 2;
  GotoXY(X + PadL, Y);
  SetChromeColors;
  Write(Msg);
end;

procedure AboutBox;
var
  W, H, X, Y, BX, Ev: Integer;
  Ch, UpCh: Char;
  Line2, MemS: String;
  MEv: TMouseEvent;
begin
  SetHostModal(True);
  Line2 := 'Target: ' + TargetName;
  if MemAvailKB > 0 then
  begin
    Str(MemAvailKB, MemS);
    Line2 := Line2 + ', Free: ' + MemS + ' KB';
  end;
  W := 34;
  H := 7;
  DrawBox(W, H, 'About Pano', X, Y);

  WriteCenteredBoxLine(X, Y + 2, W, 'Pano - PASTA/80 & IR4th IDE');
  WriteCenteredBoxLine(X, Y + 3, W, Line2);

  BX := X + W - 6;
  if BX < X + 2 then BX := X + 2;
  GotoXY(BX, Y + H - 2);
  WriteDialogButton('OK', True);
  SetChromeColors;

  while True do
  begin
    Ev := ReadKeyEvent(Ch);
    if (Ev = evEnter) or (Ev = evEsc) or (Ev = evCancel) then
      Break
    else if Ev = evChar then
    begin
      UpCh := UpCase(Ch);
      if (Ch = ' ') or (UpCh = 'O') then
        Break;
    end
    else if Ev = evMouse then
    begin
      GetMouseEvent(MEv);
      if (MEv.Action = MouseActionDown) and ((MEv.Buttons and MouseLeftButton) <> 0) then
      begin
        if ((MEv.Y + 1) = Y + H - 2) and (MEv.X + 1 >= BX) and (MEv.X + 1 <= BX + 3) then
          Break;
      end;
    end;
  end;

  RestoreBox(Y, H);
  SetEditorColors;
  PlaceCursor;
  CursorOn;
end;

function PromptBoxEx(Title, LabelText, OkBtn, AltBtn: String; var Value: TFileName): Integer;
var
  W, H, X, Y, FieldW, VisStart, VisLen, PosIdx, Ev, Btn, BtnCount, Res, Hit, SX, SY: Integer;
  Ch: Char;
  MEv: TMouseEvent;
begin
  SetHostModal(True);
  W := 48;
  H := 7;
  DrawBox(W, H, Title, X, Y);

  if Length(LabelText) > W - 4 then
    LabelText := Copy(LabelText, 1, W - 4);
  GotoXY(X + 2, Y + 2);
  SetChromeColors;
  Write(LabelText);

  Btn := 0;
  if AltBtn = '' then BtnCount := 2 else BtnCount := 3;
  DrawDialogButtons(X, Y + 5, W, Btn, BtnCount, OkBtn, AltBtn);

  FieldW := W - 4;
  if FieldW < 4 then FieldW := 4;
  VisStart := 1;
  PosIdx := Length(Value) + 1;
  Res := 0;

  while True do
  begin
    CursorOff;
    if PosIdx < 1 then PosIdx := 1;
    if PosIdx > Length(Value) + 1 then PosIdx := Length(Value) + 1;
    if PosIdx < VisStart then VisStart := PosIdx;
    if PosIdx >= VisStart + FieldW then VisStart := PosIdx - FieldW + 1;
    if (VisStart > 1) and (Length(Value) - VisStart + 1 < FieldW - 1) then
    begin
      VisStart := Length(Value) - FieldW + 2;
      if VisStart < 1 then VisStart := 1;
    end;
    GotoXY(X + 2, Y + 3);
    SetBarColors;
    VisLen := Length(Value) - VisStart + 1;
    if VisLen > FieldW then VisLen := FieldW;
    if VisLen < 0 then VisLen := 0;
    Write(Copy(Value, VisStart, VisLen));
    WriteSpaces(FieldW - VisLen);
    GotoXY(X + 2 + (PosIdx - VisStart), Y + 3);
    CursorOn;

    Ev := ReadKeyEvent(Ch);
    if (Ev = evEsc) or (Ev = evExit) or (Ev = evCancel) then
    begin
      Res := 0;
      Break;
    end
    else if (Ev = evTab) and (BtnCount > 1) then
    begin
      Btn := (Btn + 1) mod BtnCount;
      DrawDialogButtons(X, Y + 5, W, Btn, BtnCount, OkBtn, AltBtn);
    end
    else if Ev = evEnter then
    begin
      if Btn = 0 then Res := 1
      else if (AltBtn <> '') and (Btn = 1) then Res := 2
      else Res := 0;
      Break;
    end
    else if Ev = evLeft then
    begin
      if PosIdx > 1 then Dec(PosIdx);
    end
    else if Ev = evRight then
    begin
      if PosIdx <= Length(Value) then Inc(PosIdx);
    end
    else if Ev = evHome then
      PosIdx := 1
    else if Ev = evEnd then
      PosIdx := Length(Value) + 1
    else if Ev = evBacksp then
    begin
      if PosIdx > 1 then
      begin
        Delete(Value, PosIdx - 1, 1);
        Dec(PosIdx);
      end;
    end
    else if Ev = evDel then
    begin
      if PosIdx <= Length(Value) then
        Delete(Value, PosIdx, 1);
    end
    else if Ev = evChar then
    begin
      if Length(Value) < 64 then
      begin
        Insert(Ch, Value, PosIdx);
        Inc(PosIdx);
      end;
    end
    else if Ev = evMouse then
    begin
      GetMouseEvent(MEv);
      if (MEv.Action = MouseActionDown) and ((MEv.Buttons and MouseLeftButton) <> 0) then
      begin
        SX := MEv.X + 1;
        SY := MEv.Y + 1;
        if SY = Y + 3 then
        begin
          if (SX >= X + 2) and (SX < X + 2 + FieldW) then
          begin
            PosIdx := VisStart + (SX - (X + 2));
            if PosIdx > Length(Value) + 1 then PosIdx := Length(Value) + 1;
          end;
        end
        else if SY = Y + 5 then
        begin
          Hit := HitDialogButtons(SX, X, W, OkBtn, AltBtn);
          if Hit >= 0 then
          begin
            Res := Hit;
            Break;
          end;
        end;
      end;
    end;
  end;

  RestoreBox(Y, H);
  SetEditorColors;
  PlaceCursor;
  CursorOn;
  PromptBoxEx := Res;
end;

function PromptBox(Title, LabelText: String; var Value: TFileName): Boolean;
begin
  PromptBox := PromptBoxEx(Title, LabelText, 'OK', '', Value) = 1;
end;

function SelectFileBoxEx(OkBtn, AltBtn: String; var OutName: TFileName): Integer;
const
  MaxDirEntries = 128;
var
  Entries: array[0..127] of String[32];
  Count, W, H, X, Y, ListRows, HalfList, Sel, TopIdx, I, Ev, SX, SY, ClickIdx, MaxTop, Btn, BtnCount, Res, Hit: Integer;
  CurDir, BrowseDir, DirName, Mask, DefaultDir: String;
  InitSR: SearchRec;
  Ch, UpCh: Char;
  MEv: TMouseEvent;

  procedure SortRange(Lo, Hi: Integer);
  var
    I, J, K, LA, LB, Cmp: Integer;
    CA, CB: Char;
    Key: String[32];
  begin
    for I := Lo + 1 to Hi do
    begin
      Key := Entries[I];
      LB := Length(Key);
      J := I - 1;
      while J >= Lo do
      begin
        LA := Length(Entries[J]);
        Cmp := 0;
        K := 1;
        while (K <= LA) and (K <= LB) do
        begin
          CA := UpCase(Entries[J][K]);
          CB := UpCase(Key[K]);
          if CA <> CB then
          begin
            if CA > CB then Cmp := 1 else Cmp := -1;
            Break;
          end;
          Inc(K);
        end;
        if Cmp = 0 then
        begin
          if LA > LB then Cmp := 1 else if LA < LB then Cmp := -1;
        end;
        if Cmp <= 0 then Break;
        Entries[J + 1] := Entries[J];
        Dec(J);
      end;
      Entries[J + 1] := Key;
    end;
  end;

  procedure LoadEntries;
  var
    SR: SearchRec;
    DirStart, FileStart: Integer;
  begin
    GotoXY(X + 2, Y + 2);
    SetChromeColors;
    Write('Scanning...');
    if KeyPressed then ;
    Count := 0;
    if BrowseDir = '/' then
    begin
      CurDir := '/';
      Mask := '/*';
    end
    else if (BrowseDir <> '') and (BrowseDir[1] = '/') then
    begin
      CurDir := BrowseDir;
      Entries[0] := '../';
      Count := 1;
      Mask := BrowseDir + '/*';
    end
    else
    begin
      GetDir(0, CurDir);
      if BrowseDir <> '' then
      begin
        if (Length(CurDir) > 0) and (CurDir[Length(CurDir)] <> '/') and (CurDir[Length(CurDir)] <> ':') then
          CurDir := CurDir + '/';
        CurDir := CurDir + BrowseDir;
        Entries[0] := '../';
        Count := 1;
        Mask := BrowseDir + '/*';
      end
      else
        Mask := '*';
    end;
    DirStart := Count;
    FindFirst(Mask, Directory, SR);
    while (DosError = 0) and (Count < MaxDirEntries) do
    begin
      if ((SR.Attr and Directory) <> 0) and (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        Entries[Count] := Copy(SR.Name, 1, 31) + '/';
        Inc(Count);
      end;
      FindNext(SR);
    end;
    FindClose(SR);
    SortRange(DirStart, Count - 1);

    FileStart := Count;
    FindFirst(Mask, AnyFile, SR);
    while (DosError = 0) and (Count < MaxDirEntries) do
    begin
      if (SR.Attr and Directory) = 0 then
        if HasFileExt(SR.Name, '.pas') or HasFileExt(SR.Name, '.inc') or
           HasFileExt(SR.Name, '.ir4') or HasFileExt(SR.Name, '.txt') or
           HasFileExt(SR.Name, '.md') or
           (HasIdeRunner and (AltBtn = 'Delete') and HasFileExt(SR.Name, '.tga')) then
        begin
          Entries[Count] := Copy(SR.Name, 1, 32);
          Inc(Count);
        end;
      FindNext(SR);
    end;
    FindClose(SR);
    SortRange(FileStart, Count - 1);
  end;

  procedure DrawListRow(R: Integer);
  var
    Idx, MaxNameW: Integer;
    LineS: String;
  begin
    MaxNameW := W - 4;
    if MaxNameW < 4 then MaxNameW := 4;
    Idx := TopIdx + R;
    GotoXY(X + 1, Y + 2 + R);
    if (Idx < Count) and (Idx = Sel) then
    begin
      SetBarColors;
      LineS := Copy(Entries[Idx], 1, MaxNameW);
      Write('[', LineS);
      WriteSpaces(MaxNameW - Length(LineS));
      Write(']');
    end
    else
    begin
      SetChromeColors;
      if Idx < Count then
      begin
        LineS := Copy(Entries[Idx], 1, MaxNameW);
        Write(' ', LineS);
        WriteSpaces(MaxNameW - Length(LineS) + 1);
      end
      else
        WriteSpaces(MaxNameW + 2);
    end;
  end;

  procedure DrawList;
  var
    R, MaxNameW, MaxPathW: Integer;
    PathS, TitleS: String;
  begin
    CursorOff;
    MaxNameW := W - 4;
    if MaxNameW < 4 then MaxNameW := 4;

    MaxPathW := W - 2;
    if MaxPathW < 4 then MaxPathW := 4;
    PathS := CurDir;
    if Length(PathS) > MaxPathW then
      PathS := '...' + Copy(PathS, Length(PathS) - MaxPathW + 4, MaxPathW - 3);
    TitleS := PathS;
    GotoXY(X, Y);
    SetBarColors;
    Write(' ', TitleS);
    WriteSpaces(W - 1 - Length(TitleS));

    GotoXY(X + W - 3, Y + 1);
    SetChromeColors;
    Write('[^]');

    for R := 0 to ListRows - 1 do
      DrawListRow(R);

    GotoXY(X + W - 3, Y + H - 3);
    SetChromeColors;
    Write('[v]');
    DrawDialogButtons(X, Y + H - 2, W, Btn, BtnCount, OkBtn, AltBtn);
  end;

  procedure MoveSel(NewSel: Integer);
  var
    OldSel, OldTop: Integer;
  begin
    if Count <= 0 then Exit;
    if NewSel < 0 then NewSel := 0;
    if NewSel >= Count then NewSel := Count - 1;
    if NewSel = Sel then Exit;
    OldSel := Sel;
    OldTop := TopIdx;
    Sel := NewSel;
    MaxTop := Count - ListRows;
    if MaxTop < 0 then MaxTop := 0;
    if Sel < TopIdx then
    begin
      if Sel >= TopIdx - HalfList then
        TopIdx := TopIdx - HalfList
      else
        TopIdx := Sel - HalfList;
      if TopIdx < 0 then TopIdx := 0;
    end
    else if Sel >= TopIdx + ListRows then
    begin
      if Sel < TopIdx + ListRows + HalfList then
        TopIdx := TopIdx + HalfList
      else
        TopIdx := Sel - HalfList;
      if TopIdx > MaxTop then TopIdx := MaxTop;
    end;
    if TopIdx <> OldTop then
      DrawList
    else
    begin
      DrawListRow(OldSel - TopIdx);
      DrawListRow(Sel - TopIdx);
    end;
  end;

  function ActivateSelection: Boolean;
  begin
    if Entries[Sel][Length(Entries[Sel])] = '/' then
    begin
      DirName := Copy(Entries[Sel], 1, Length(Entries[Sel]) - 1);
      if DirName = '..' then
      begin
        I := Length(BrowseDir);
        while (I > 0) and (BrowseDir[I] <> '/') do
          Dec(I);
        if I > 1 then
          BrowseDir := Copy(BrowseDir, 1, I - 1)
        else if (I = 1) and (BrowseDir[1] = '/') then
          BrowseDir := '/'
        else
          BrowseDir := '';
      end
      else if BrowseDir = '' then
        BrowseDir := DirName
      else if BrowseDir = '/' then
        BrowseDir := '/' + DirName
      else
        BrowseDir := BrowseDir + '/' + DirName;
      LoadEntries;
      Sel := 0;
      TopIdx := 0;
      DrawList;
      ActivateSelection := False;
    end
    else
    begin
      if BrowseDir = '' then
        OutName := Copy(Entries[Sel], 1, 64)
      else if BrowseDir = '/' then
        OutName := Copy('/' + Entries[Sel], 1, 64)
      else
        OutName := Copy(BrowseDir + '/' + Entries[Sel], 1, 64);
      Res := 1;
      ActivateSelection := True;
    end;
  end;

  procedure DeleteSelection;
  var
    DelPath: TFileName;
    Ans: Integer;
  begin
    if (Count <= 0) or (Entries[Sel][Length(Entries[Sel])] = '/') then Exit;
    if BrowseDir = '' then
      DelPath := Copy(Entries[Sel], 1, 64)
    else if BrowseDir = '/' then
      DelPath := Copy('/' + Entries[Sel], 1, 64)
    else
      DelPath := Copy(BrowseDir + '/' + Entries[Sel], 1, 64);
    Ans := ConfirmBox('Delete File', 'Delete ' + Copy(Entries[Sel], 1, 32) + '?');
    SetHostModal(True);
    DrawBox(W, H, '', X, Y);
    if Ans = 1 then
    begin
      if DeleteFile(DelPath) then
      begin
        LoadEntries;
        if Sel >= Count then Sel := Count - 1;
        if Sel < 0 then Sel := 0;
        MaxTop := Count - ListRows;
        if MaxTop < 0 then MaxTop := 0;
        if TopIdx > MaxTop then TopIdx := MaxTop;
      end;
    end;
    DrawList;
  end;

begin
  SetHostModal(True);
  W := 44;
  H := 17;
  DrawBox(W, H, '', X, Y);
  ListRows := H - 5;
  if ListRows < 1 then ListRows := 1;
  HalfList := ListRows div 2;
  if HalfList < 1 then HalfList := 1;

  Btn := 0;
  if AltBtn = '' then BtnCount := 2 else BtnCount := 3;
  BrowseDir := '';
  I := Length(FileName);
  while (I > 0) and (FileName[I] <> '/') do
    Dec(I);
  if (I > 1) and (Pos(':', FileName) = 0) then
    BrowseDir := Copy(FileName, 1, I - 1)
  else if (I = 1) and (FileName[1] = '/') then
    BrowseDir := '/'
  else if FileName = '' then
  begin
{$ifdef FPC}
    DefaultDir := 'examples';
{$else}
    DefaultDir := RootDir + 'examples';
{$endif}
    FindFirst(DefaultDir, Directory, InitSR);
    if (DosError = 0) and ((InitSR.Attr and Directory) <> 0) then
      BrowseDir := DefaultDir;
    FindClose(InitSR);
  end;
  LoadEntries;
  Sel := 0;
  TopIdx := 0;
  DrawList;

  Res := 0;
  while True do
  begin
    Ev := ReadKeyEvent(Ch);
    if (Ev = evEsc) or (Ev = evCancel) then
      Break
    else if Ev = evTab then
    begin
      Btn := (Btn + 1) mod BtnCount;
      DrawDialogButtons(X, Y + H - 2, W, Btn, BtnCount, OkBtn, AltBtn);
    end
    else if (Ev = evUp) and (Sel > 0) then
      MoveSel(Sel - 1)
    else if (Ev = evDown) and (Sel < Count - 1) then
      MoveSel(Sel + 1)
    else if (Ev = evPgUp) and (Sel > 0) then
      MoveSel(Sel - ListRows)
    else if (Ev = evPgDn) and (Sel < Count - 1) then
      MoveSel(Sel + ListRows)
    else if (Ev = evHome) and (Count > 0) then
      MoveSel(0)
    else if (Ev = evEnd) and (Count > 0) then
      MoveSel(Count - 1)
    else if (Ev = evDel) and (AltBtn = 'Delete') then
      DeleteSelection
    else if Ev = evChar then
    begin
      UpCh := UpCase(Ch);
      for I := 1 to Count do
      begin
        if UpCase(Entries[(Sel + I) mod Count][1]) = UpCh then
        begin
          MoveSel((Sel + I) mod Count);
          Break;
        end;
      end;
    end
    else if Ev = evMouse then
    begin
      GetMouseEvent(MEv);
      if (MEv.Action = MouseActionDown) and ((MEv.Buttons and MouseLeftButton) <> 0) then
      begin
        SX := MEv.X + 1;
        SY := MEv.Y + 1;
        if (SY = Y + 1) and (SX >= X + W - 3) and (SX <= X + W - 1) then
        begin
          if TopIdx > 0 then
          begin
            Dec(TopIdx, ListRows);
            if TopIdx < 0 then TopIdx := 0;
            if Sel >= TopIdx + ListRows then
              Sel := TopIdx + ListRows - 1;
            DrawList;
          end;
        end
        else if (SY = Y + H - 3) and (SX >= X + W - 3) and (SX <= X + W - 1) then
        begin
          MaxTop := Count - ListRows;
          if MaxTop < 0 then MaxTop := 0;
          if TopIdx < MaxTop then
          begin
            Inc(TopIdx, ListRows);
            if TopIdx > MaxTop then TopIdx := MaxTop;
            if Sel < TopIdx then
              Sel := TopIdx;
            DrawList;
          end;
        end
        else if SY = Y + H - 2 then
        begin
          Hit := HitDialogButtons(SX, X, W, OkBtn, AltBtn);
          if Hit = 0 then begin Res := 0; Break; end
          else if Hit = 2 then
          begin
            if AltBtn = 'Delete' then DeleteSelection
            else begin Res := 2; Break; end;
          end
          else if (Hit = 1) and (Count > 0) then
          begin
            if ActivateSelection then begin Res := 1; Break; end;
          end;
        end
        else if (SY >= Y + 2) and (SY <= Y + 1 + ListRows) and (SX >= X + 1) and (SX <= X + W - 2) then
        begin
          ClickIdx := TopIdx + (SY - (Y + 2));
          if ClickIdx < Count then
          begin
            if ClickIdx = Sel then
            begin
              if ActivateSelection then begin Res := 1; Break; end;
            end
            else
              MoveSel(ClickIdx);
          end;
        end;
      end;
    end
    else if Ev = evEnter then
    begin
      if Btn = 0 then
      begin
        if (Count > 0) and ActivateSelection then begin Res := 1; Break; end;
      end
      else if (AltBtn <> '') and (Btn = 1) then
      begin
        if AltBtn = 'Delete' then DeleteSelection
        else begin Res := 2; Break; end;
      end
      else
      begin
        Res := 0;
        Break;
      end;
    end;
  end;

  RestoreBox(Y, H);
  SetEditorColors;
  PlaceCursor;
  CursorOn;
  SelectFileBoxEx := Res;
end;

function OpenFileBox(var OutName: TFileName): Boolean;
begin
  OpenFileBox := SelectFileBoxEx('Open', 'Delete', OutName) = 1;
end;

function EnsureVisible: Boolean;
var
  MaxTop: Integer;
  OldTop, OldColOff: Integer;
begin
  OldTop := TopLine;
  OldColOff := ColOffset;

  MaxTop := TotalLines - ViewRows + 1;
  if MaxTop < 1 then MaxTop := 1;

  if CurRow < TopLine then
  begin
    if KeyPressed then
      TopLine := CurRow - HalfPage
    else
      TopLine := CurRow;
    if TopLine < 1 then TopLine := 1;
  end
  else if CurRow >= TopLine + ViewRows then
  begin
    if KeyPressed then
      TopLine := CurRow - ViewRows + 1 + HalfPage
    else
      TopLine := CurRow - ViewRows + 1;
    if TopLine > MaxTop then TopLine := MaxTop;
  end
  else if TopLine > MaxTop then
    TopLine := MaxTop;

  if CurCol <= ColOffset then
  begin
    ColOffset := ((CurCol - 1) div HorizStep) * HorizStep;
    if ColOffset < 0 then ColOffset := 0;
  end
  else if CurCol > ColOffset + VisCols then
  begin
    ColOffset := ((CurCol - 1) div HorizStep) * HorizStep - (VisCols - HorizStep);
    if ColOffset < 0 then ColOffset := 0;
  end;

  EnsureVisible := (TopLine <> OldTop) or (ColOffset <> OldColOff);
end;
