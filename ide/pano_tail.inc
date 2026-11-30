{ pano_tail.inc - Shared event loop and main entry for pano }

{$i ide_proto.inc}
{$i buffer.inc}
{$i ui.inc}
{$i fileio.inc}

procedure HandleEvent(Ev: Integer; Ch: Char);
var
  NeedViewport, NeedRow, Joined: Boolean;
  Spaces, K: Integer;
begin
  NeedViewport := False;
  NeedRow := False;
  StatusMsg := '';
  StatusError := False;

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
      begin
        if CurRow > 1 then
        begin
          if CurRow - (ViewRows - 2) >= 1 then
          begin
            if MoveToRow(CurRow - (ViewRows - 2)) then ClampCol;
          end
          else if MoveToRow(1) then
            ClampCol;
        end;
      end;
    evPgDn:
      begin
        if CurRow < TotalLines then
        begin
          if CurRow + (ViewRows - 2) <= TotalLines then
          begin
            if MoveToRow(CurRow + (ViewRows - 2)) then ClampCol;
          end
          else if MoveToRow(TotalLines) then
            ClampCol;
        end;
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
    evBacksp:
      if DeleteCharBefore(Joined) then
      begin
        if Joined then NeedViewport := True else NeedRow := True;
      end;
    evDel:
      if DeleteCharAt(Joined) then
      begin
        if Joined then NeedViewport := True else NeedRow := True;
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

  if EnsureVisible then
    NeedViewport := True;

  CursorOff;
  if NeedViewport then
    DrawViewport
  else if NeedRow then
    DrawViewportRow(ViewTop + (CurRow - TopLine), CurRow);
  DrawHeader;
  DrawStatus;
  PlaceCursor;
  CursorOn;
end;

procedure InitEditor;
begin
  ScrCols := ScreenWidth;
  ScrRows := ScreenHeight;
  if ScrCols < 20 then ScrCols := 20;
  if ScrRows < 6 then ScrRows := 6;
  VisCols := ScrCols - 1;
  ViewRows := ScrRows - 4;
  HalfPage := ViewRows div 2;
  if HalfPage < 1 then HalfPage := 1;
  StatusRow := ScrRows - 2;
  HelpRow1 := ScrRows - 1;
  HelpRow2 := ScrRows;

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
  Ev: Integer;
  Ch: Char;

begin
  InitEditor;
  DrawAll;
  while Running do
  begin
    Ev := ReadKeyEvent(Ch);
    HandleEvent(Ev, Ch);
  end;
  FreeAllLines;
  TextColor(White);
  TextBackground(Black);
  ClrScr;
  CursorOn;
end.
