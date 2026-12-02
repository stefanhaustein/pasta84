{ pano_tail.inc - Shared event loop and main entry for pano }

{$i buffer.inc}
{$i ui.inc}
{$i fileio.inc}

function UpdateLayout: Boolean;
var
  NewCols, NewRows: Integer;
begin
  NewCols := ScreenWidth;
  NewRows := ScreenHeight;
  if NewCols < 20 then NewCols := 20;
  if NewRows < 6 then NewRows := 6;
  if (NewCols = ScrCols) and (NewRows = ScrRows) then
  begin
    UpdateLayout := False;
    Exit;
  end;
  ScrCols := NewCols;
  ScrRows := NewRows;
  VisCols := ScrCols - 1;
  ViewRows := ScrRows - 4;
  HalfPage := ViewRows div 2;
  if HalfPage < 1 then HalfPage := 1;
  StatusRow := ScrRows - 2;
  HelpRow1 := ScrRows - 1;
  HelpRow2 := ScrRows;
  UpdateLayout := True;
end;

procedure HandleEvent(Ev: Integer; Ch: Char);
var
  NeedViewport, NeedRow, Joined, Ok, PrevErr: Boolean;
  Spaces, K, Step, Target: Integer;
  PrevStatus: TStatusMsg;
begin
  if Ev = evNone then Exit;
  NeedViewport := False;
  NeedRow := False;
  PrevStatus := StatusMsg;
  PrevErr := StatusError;

  case Ev of
    evUp:
      if (CurRow > 1) and MoveToRow(CurRow - 1) then
        ClampCol;
    evDown:
      if (CurRow < TotalLines) and MoveToRow(CurRow + 1) then
        ClampCol;
    evLeft:
      if CurCol > 1 then
        Dec(CurCol)
      else if (CurRow > 1) and MoveToRow(CurRow - 1) then
        CurCol := Length(CurLine) + 1;
    evRight:
      if CurCol <= Length(CurLine) then
        Inc(CurCol)
      else if (CurRow < TotalLines) and MoveToRow(CurRow + 1) then
        CurCol := 1;
    evHome:
      CurCol := 1;
    evEnd:
      CurCol := Length(CurLine) + 1;
    evPgUp:
      if CurRow > 1 then
      begin
        Step := ViewRows - 2;
        if Step < 1 then Step := 1;
        Target := CurRow - Step;
        if Target < 1 then Target := 1;
        if MoveToRow(Target) then ClampCol;
      end;
    evPgDn:
      if CurRow < TotalLines then
      begin
        Step := ViewRows - 2;
        if Step < 1 then Step := 1;
        Target := CurRow + Step;
        if Target > TotalLines then Target := TotalLines;
        if MoveToRow(Target) then ClampCol;
      end;
    evChar:
      if InsertChar(Ch) then
        NeedRow := True;
    evTab:
      begin
        Spaces := 4 - ((CurCol - 1) mod 4);
        for K := 1 to Spaces do
          if InsertChar(' ') then NeedRow := True else Break;
      end;
    evEnter:
      if SplitLine then
        NeedViewport := True;
    evBacksp, evDel:
      begin
        if Ev = evBacksp then
          Ok := DeleteCharBefore(Joined)
        else
          Ok := DeleteCharAt(Joined);
        if Ok then
        begin
          if Joined then NeedViewport := True else NeedRow := True;
        end;
      end;
    evCut:
      begin
        CutCurrentLine;
        NeedViewport := True;
      end;
    evUncut:
      if UncutLine then
        NeedViewport := True;
    evWrite:
      DoWriteOut;
    evCompile:
      if HasIdeRunner then DoIdeAction('C');
    evRun:
      if HasIdeRunner then DoIdeAction('R');
    evExit:
      begin
        DoExit;
        if not Running then Exit;
      end;
  end;

  if CurRow < 1 then CurRow := 1;
  if CurCol < 1 then CurCol := 1;

  if UpdateLayout then
  begin
    EnsureVisible;
    DrawAll;
    Exit;
  end;

  if EnsureVisible then
    NeedViewport := True;

  CursorOff;
  if NeedViewport then
    DrawViewport
  else if NeedRow then
    DrawViewportRow(ViewTop + (CurRow - TopLine), CurRow);
  if (StatusMsg <> PrevStatus) or (StatusError <> PrevErr) then
    DrawStatus;
  if not KeyPressed then
  begin
    DrawHeaderPos;
    SetEditorColors;
    PlaceCursor;
    CursorOn;
  end
  else
    HdrPosDirty := True;
end;

procedure InitEditor;
begin
  ScrCols := 0;
  ScrRows := 0;
  UpdateLayout;

  InitBuffer;
  FileName := '';
  Running := True;
  StatusMsg := '';
  StatusError := False;

  if ParamCount >= 1 then
    LoadFile(ParamStr(1));
  if HasIdeRunner then
    ResumeIdeState;
end;

var
  Ev, IdleTicks: Integer;
  Ch: Char;

begin
  InitEditor;
  DrawAll;
  IdleTicks := 0;
  while Running do
  begin
    while not KeyPressed do
    begin
      if HdrPosDirty then
      begin
        CursorOff;
        DrawHeaderPos;
        SetEditorColors;
        PlaceCursor;
        CursorOn;
      end;
      Delay(20);
      Inc(IdleTicks);
      if IdleTicks >= 10 then
      begin
        IdleTicks := 0;
        if UpdateLayout then
        begin
          EnsureVisible;
          DrawAll;
        end;
      end;
    end;
    IdleTicks := 0;
    Ev := ReadKeyEvent(Ch);
    HandleEvent(Ev, Ch);
  end;
  FreeAllLines;
  TextColor(White);
  TextBackground(Black);
  ClrScr;
  CursorOn;
end.
