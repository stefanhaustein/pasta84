{ ui.inc - Screen rendering and viewport scrolling for pano }

procedure SetEditorColors;
begin
  TextColor(Yellow);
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
  TextColor(Yellow);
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

{ Fill the header/menu bar across all ScrCols without calling ClrEol: on Agon with
  scroll protection, writing column 80 sets a pending newline that ClrEol's
  trailing space would execute onto row 2; the next GotoXY cancels it safely. }
function MenuBarWidth: Integer;
begin
  if HasIdeRunner then
    MenuBarWidth := 21
  else
    MenuBarWidth := 16;
end;

function MenuColX(Idx: Integer): Integer;
begin
  case Idx of
    0: MenuColX := 1;
    1: MenuColX := 7;
    2: MenuColX := 13;
    3: MenuColX := 17;
  else
    MenuColX := 1;
  end;
end;

procedure WriteMenuTitle(Idx, ActiveMenu: Integer; Title: String);
begin
  if Idx = ActiveMenu then
    SetBarColors
  else
    SetChromeColors;
  Write(Title);
end;

procedure DrawHeaderBar(ActiveMenu: Integer);
var
  BarW, Gap: Integer;
begin
  BarW := MenuBarWidth;
  GotoXY(1, 1);
  WriteMenuTitle(0, ActiveMenu, ' File ');
  WriteMenuTitle(1, ActiveMenu, ' Edit ');
  WriteMenuTitle(2, ActiveMenu, ' Go ');
  if HasIdeRunner then
    WriteMenuTitle(3, ActiveMenu, ' Run ');
  SetChromeColors;
  if VisCols - BarW >= 10 then
  begin
    Gap := ScrCols - BarW - 9;
    WriteSpaces(Gap);
    Write('Esc:Menu ');
  end
  else
    WriteSpaces(ScrCols - BarW);
  SetBarColors;
end;

procedure DrawHeader;
begin
  DrawHeaderBar(-1);
end;

procedure DrawStatus;
var
  RightWidth, LeftLen, MaxLeftLen, Gap: Integer;
  LeftText: String;
begin
  GotoXY(1, StatusRow);
  if StatusError then
  begin
    SetErrorColors;
    if Length(StatusMsg) > VisCols then
      Write(Copy(StatusMsg, 1, VisCols))
    else
      Write(StatusMsg);
    ClrEol;
    LastRightWidth := 0;
    HdrPosDirty := False;
    Exit;
  end;

  RightWidth := IntWidth(CurRow) + 1 + IntWidth(CurCol) + 1 + IntWidth(TotalLines);
  if Modified then
    Inc(RightWidth, 2);

  if StatusMsg <> '' then
    LeftText := StatusMsg
  else if FileName <> '' then
    LeftText := FileName
  else
    LeftText := '[New Buffer]';

  LeftLen := Length(LeftText);
  MaxLeftLen := VisCols - 3 - RightWidth;
  if MaxLeftLen < 0 then MaxLeftLen := 0;
  if LeftLen > MaxLeftLen then
    LeftLen := MaxLeftLen;

  Gap := VisCols - 2 - LeftLen - RightWidth;
  if Gap < 1 then Gap := 1;

  SetBarColors;
  Write(' ');
  if Length(LeftText) > LeftLen then
    Write(Copy(LeftText, 1, LeftLen))
  else
    Write(LeftText);
  WriteSpaces(Gap);
  if Modified then
    Write('* ');
  Write(CurRow, ':', CurCol, '/', TotalLines, ' ');
  ClrEol;
  LastRightWidth := RightWidth;
  HdrPosDirty := False;
end;

procedure DrawStatusPos;
var
  RightWidth, LeftLen, Span: Integer;
begin
  if StatusError or (LastRightWidth <= 0) then
  begin
    DrawStatus;
    Exit;
  end;
  RightWidth := IntWidth(CurRow) + 1 + IntWidth(CurCol) + 1 + IntWidth(TotalLines);
  if Modified then
    Inc(RightWidth, 2);
  if StatusMsg <> '' then
    LeftLen := Length(StatusMsg)
  else if FileName <> '' then
    LeftLen := Length(FileName)
  else
    LeftLen := 12;
  Span := RightWidth;
  if LastRightWidth > Span then
    Span := LastRightWidth;
  if 3 + LeftLen + Span > VisCols then
  begin
    DrawStatus;
    Exit;
  end;
  GotoXY(VisCols - Span, StatusRow);
  SetBarColors;
  WriteSpaces(Span - RightWidth);
  if Modified then
    Write('* ');
  Write(CurRow, ':', CurCol, '/', TotalLines, ' ');
  ClrEol;
  LastRightWidth := RightWidth;
  HdrPosDirty := False;
end;

procedure WriteSlice(var S: String);
var
  I, EndCol: Integer;
begin
  if ColOffset < Length(S) then
  begin
    EndCol := ColOffset + VisCols;
    if EndCol > Length(S) then
      EndCol := Length(S);
    for I := ColOffset + 1 to EndCol do
      Write(S[I]);
  end;
end;

procedure DrawViewportRow(ScreenRow, FileRow: Integer);
begin
  GotoXY(1, ScreenRow);
  SetEditorColors;
  if FileRow = CurRow then
    WriteSlice(CurLine)
  else if (FileRow >= 1) and (FileRow <= TotalLines) and (Lines[FileRow] <> nil) then
    WriteSlice(Lines[FileRow]^);
  ClrEol;
end;

procedure DrawViewport;
var
  I: Integer;
begin
  for I := 0 to ViewRows - 1 do
    DrawViewportRow(ViewTop + I, TopLine + I);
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

function GetMenuStr(Idx: Integer): String;
begin
  case Idx of
    0: GetMenuStr := Chr(evWrite)   + 'Write Out (^O)|' +
                     Chr(evExit)    + 'Exit      (^X)';
    1: GetMenuStr := Chr(evCut)     + 'Cut Line  (^K)|' +
                     Chr(evUncut)   + 'Uncut     (^U)|' +
                     Chr(evDel)     + 'Del Char  (^D)';
    2: GetMenuStr := Chr(evHome)    + 'Begin Ln  (^A)|' +
                     Chr(evEnd)     + 'End Ln    (^E)|' +
                     Chr(evPgUp)    + 'Prev Page (^Y)|' +
                     Chr(evPgDn)    + 'Next Page (^V)';
    3: GetMenuStr := Chr(evCompile) + 'Build     (^B)|' +
                     Chr(evRun)     + 'Run       (^R)';
  else
    GetMenuStr := '';
  end;
end;

function RunDropdown(X: Integer; MenuStr: String; var NavEv: Integer): Integer;
const
  MaxMenuItems = 8;
var
  Starts, Lens, Evs: array[0..7] of Integer;
  Count, MaxW, I, P, L, BoxW, Sel, OldSel, Ev, Res: Integer;
  Ch, UpCh: Char;

  procedure DrawItem(Idx: Integer; Selected: Boolean);
  var
    K: Integer;
  begin
    if ViewTop + Idx > ViewTop + ViewRows - 1 then Exit;
    GotoXY(X, ViewTop + Idx);
    if Selected then
      SetBarColors
    else
      SetChromeColors;
    Write(' ');
    for K := Starts[Idx] to Starts[Idx] + Lens[Idx] - 1 do
      Write(MenuStr[K]);
    WriteSpaces(MaxW - Lens[Idx] + 1);
  end;

begin
  Count := 0;
  MaxW := 0;
  L := Length(MenuStr);
  P := 1;
  while (P <= L) and (Count < MaxMenuItems) do
  begin
    Evs[Count] := Ord(MenuStr[P]);
    Inc(P);
    Starts[Count] := P;
    while (P <= L) and (MenuStr[P] <> '|') do
      Inc(P);
    Lens[Count] := P - Starts[Count];
    if Lens[Count] > MaxW then
      MaxW := Lens[Count];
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
        if (Lens[I] > 0) and (UpCase(MenuStr[Starts[I]]) = UpCh) then
        begin
          Res := Evs[I];
          Break;
        end;
      if Res <> evNone then Break;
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
  Active, MenuCount, Ev, NavEv: Integer;
begin
  CursorOff;
  if HasIdeRunner then
    MenuCount := 4
  else
    MenuCount := 3;
  Active := StartMenu;
  if (Active < 0) or (Active >= MenuCount) then
    Active := 0;

  repeat
    DrawHeaderBar(Active);
    Ev := RunDropdown(MenuColX(Active), GetMenuStr(Active), NavEv);
    if NavEv = evLeft then
      Active := (Active + MenuCount - 1) mod MenuCount
    else if NavEv = evRight then
      Active := (Active + 1) mod MenuCount;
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
  for I := 0 to H - 1 do
    if Y + I <= ViewTop + ViewRows - 1 then
      DrawViewportRow(Y + I, TopLine + (Y - ViewTop) + I);
end;

function ConfirmBox(Title, Msg: String): Integer;
var
  W, H, X, Y, Sel, PadL, Ev, Res: Integer;
  Ch, UpCh: Char;

  procedure DrawBtn(Idx: Integer; BtnText: String);
  begin
    if Idx = Sel then
      SetBarColors
    else
      SetChromeColors;
    Write(BtnText);
  end;

  procedure DrawButtons;
  var
    BtnRow, BX: Integer;
  begin
    BtnRow := Y + H - 2;
    if BtnRow <= Y then BtnRow := Y + 1;
    BX := X + (W - 24) div 2;
    if BX < X + 1 then BX := X + 1;
    GotoXY(BX, BtnRow);
    DrawBtn(0, ' Yes ');
    SetChromeColors;
    Write('  ');
    DrawBtn(1, ' No ');
    SetChromeColors;
    Write('  ');
    DrawBtn(2, ' Cancel ');
  end;

begin
  W := Length(Msg) + 4;
  if W < 30 then W := 30;
  H := 5;
  DrawBox(W, H, Title, X, Y);

  if Length(Msg) > W - 2 then
    Msg := Copy(Msg, 1, W - 2);
  PadL := (W - Length(Msg)) div 2;
  GotoXY(X + PadL, Y + 1);
  SetChromeColors;
  Write(Msg);

  Sel := 0;
  DrawButtons;
  Res := -1;
  while True do
  begin
    Ev := ReadKeyEvent(Ch);
    if (Ev = evLeft) then
    begin
      Sel := (Sel + 2) mod 3;
      DrawButtons;
    end
    else if (Ev = evRight) or (Ev = evTab) then
    begin
      Sel := (Sel + 1) mod 3;
      DrawButtons;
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
    end;
  end;

  RestoreBox(Y, H);
  SetEditorColors;
  PlaceCursor;
  CursorOn;
  ConfirmBox := Res;
end;

function PromptBox(Title, LabelText: String; var Value: TFileName): Boolean;
var
  W, H, X, Y, FieldW, VisStart, Ev: Integer;
  Ch: Char;
  Res: Boolean;
begin
  W := 48;
  H := 5;
  DrawBox(W, H, Title, X, Y);

  if Length(LabelText) > W - 4 then
    LabelText := Copy(LabelText, 1, W - 4);
  GotoXY(X + 2, Y + 1);
  SetChromeColors;
  Write(LabelText);

  GotoXY(X + 2, Y + 3);
  SetChromeColors;
  if W >= 24 then
    Write('Enter:OK  Esc:Cancel');

  FieldW := W - 4;
  if FieldW < 4 then FieldW := 4;
  Res := False;

  while True do
  begin
    CursorOff;
    GotoXY(X + 2, Y + 2);
    SetBarColors;
    if Length(Value) >= FieldW then
      VisStart := Length(Value) - FieldW + 2
    else
      VisStart := 1;
    Write(Copy(Value, VisStart, FieldW - 1));
    WriteSpaces(FieldW - (Length(Value) - VisStart + 1));
    GotoXY(X + 2 + (Length(Value) - VisStart + 1), Y + 2);
    CursorOn;

    Ev := ReadKeyEvent(Ch);
    if (Ev = evEsc) or (Ev = evExit) or (Ev = evCancel) then
    begin
      Res := False;
      Break;
    end
    else if Ev = evEnter then
    begin
      Res := True;
      Break;
    end
    else if Ev = evBacksp then
    begin
      if Length(Value) > 0 then
        Delete(Value, Length(Value), 1);
    end
    else if Ev = evChar then
    begin
      if Length(Value) < 64 then
        Value := Value + Ch;
    end;
  end;

  RestoreBox(Y, H);
  SetEditorColors;
  PlaceCursor;
  CursorOn;
  PromptBox := Res;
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
    if CurRow >= TopLine - HalfPage then
      TopLine := TopLine - HalfPage
    else
      TopLine := CurRow - HalfPage;
    if TopLine < 1 then TopLine := 1;
  end
  else if CurRow >= TopLine + ViewRows then
  begin
    if CurRow < TopLine + ViewRows + HalfPage then
      TopLine := TopLine + HalfPage
    else
      TopLine := CurRow - HalfPage;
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
