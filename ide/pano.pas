program Pano;

{$A+,U-}

{$ifdef FPC}
{$mode tp}
uses Crt;
{$endif}

{$i ide_proto.inc}

const
  MaxLines   = 1000;
  ViewTop    = 2;
  HorizStep  = 20;

{$ifdef FPC}
  ErrFileNotFound = 2;
{$else}
  ErrFileNotFound = 1;
{$endif}
  HasIdeRunner    = True;

  evNone    = 0;
  evChar    = 1;
  evUp      = 2;
  evDown    = 3;
  evLeft    = 4;
  evRight   = 5;
  evHome    = 6;
  evEnd     = 7;
  evPgUp    = 8;
  evPgDn    = 9;
  evEnter   = 10;
  evBacksp  = 11;
  evDel     = 12;
  evExit    = 13;
  evWrite   = 14;
  evCut     = 15;
  evUncut   = 16;
  evTab     = 17;
  evEsc     = 18;
  evCancel  = 19;
  evCompile = 20;
  evRun     = 21;

type
  PString = ^String;

var
  ScrCols, ScrRows, VisCols: Integer;
  ViewRows, HalfPage: Integer;
  StatusRow: Integer;
  Lines: array[1..MaxLines] of PString;
  FileName: TFileName;
  CurLine: String;
  CurLineDirty: Boolean;
  CutLine: String;
  HasCut: Boolean;
  CurRow, CurCol: Integer;
  TopLine, ColOffset: Integer;
  TotalLines: Integer;
  Modified: Boolean;
  StatusMsg: TStatusMsg;
  StatusError: Boolean;
  Running: Boolean;
  LastRightWidth: Integer;
  HdrPosDirty: Boolean;

{$ifdef FPC}
function MaxAvail: LongInt;
begin
  MaxAvail := 65536;
end;

procedure DefragMem;
begin
end;

function MemAvailKB: Integer;
begin
  MemAvailKB := 0;
end;
{$else}
function MemAvailKB: Integer; external 'pas_memavail_kb';
{$endif}

function DecodeCommonKey(Ch: Char): Integer;
begin
  case Ch of
    #1:   DecodeCommonKey := evHome;
    #3:   DecodeCommonKey := evCancel;
    #4:   DecodeCommonKey := evDel;
    #5:   DecodeCommonKey := evEnd;
    #8:   DecodeCommonKey := evBacksp;
    #9:   DecodeCommonKey := evTab;
    #11:  DecodeCommonKey := evCut;
    #13:  DecodeCommonKey := evEnter;
    #15:  DecodeCommonKey := evWrite;
    #21:  DecodeCommonKey := evUncut;
    #22:  DecodeCommonKey := evPgDn;
    #24:  DecodeCommonKey := evExit;
    #25:  DecodeCommonKey := evPgUp;
    #127: DecodeCommonKey := evBacksp;
  else
    if (Ch >= #32) and (Ch <= #126) then
      DecodeCommonKey := evChar
    else
      DecodeCommonKey := evNone;
  end;
end;

function ReadKeyEvent(var Ch: Char): Integer;
var
  Ev: Integer;
begin
  repeat
    Ch := ReadKey;
    if Ch = #0 then
    begin
      Ch := ReadKey;
      case Ch of
        #71: Ev := evHome;
        #72: Ev := evUp;
        #73: Ev := evPgUp;
        #75: Ev := evLeft;
        #77: Ev := evRight;
        #79: Ev := evEnd;
        #80: Ev := evDown;
        #81: Ev := evPgDn;
        #83: Ev := evDel;
        #68: Ev := evEsc;
      else
        Ev := evNone;
      end;
    end
    else if Ch = #27 then
      Ev := evEsc
    else if Ch = #2 then
      Ev := evCompile
    else if Ch = #18 then
      Ev := evRun
    else
      Ev := DecodeCommonKey(Ch);
  until Ev <> evNone;
  ReadKeyEvent := Ev;
end;

{$i pano_buf.inc}
{$i pano_ui.inc}
{$i pano_io.inc}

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
  ViewRows := ScrRows - 2;
  HalfPage := ViewRows div 2;
  if HalfPage < 1 then HalfPage := 1;
  StatusRow := ScrRows;
  UpdateLayout := True;
end;

procedure HandleEvent(Ev: Integer; Ch: Char);
var
  NeedViewport, NeedRow, Joined, Ok, PrevErr: Boolean;
  Spaces, K, Step, Target, NextEv: Integer;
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
    evEsc:
      begin
        NextEv := RunMenu(0);
        if NextEv <> evNone then
        begin
          HandleEvent(NextEv, #0);
          Exit;
        end;
      end;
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
    DrawStatusPos;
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
        DrawStatusPos;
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
