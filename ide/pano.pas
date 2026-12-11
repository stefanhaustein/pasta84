program Pano;

{$A+,U-}

{$ifdef FPC}
{$mode tp}
uses Crt, Dos{$ifdef UNIX}, BaseUnix, TermIO{$endif};
{$else}
{$i dos.pas}
{$i sysutils.pas}
{$endif}

{$i ide_proto.inc}

const
  InitLineCap = 64;
  ViewTop     = 2;
  HorizStep   = 20;

{$ifdef FPC}
  ErrFileNotFound = 2;
  ExeExt          = '';
{$else}
  ErrFileNotFound = 1;
{$endif}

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
  evRun      = 21;
  evOpen     = 22;
  evMainFile = 23;
  evSaveAs   = 24;
  evGoto     = 25;
  evFind     = 26;
  evFindNext = 27;
  evNew      = 28;

type
  PString = ^String;
  TLineArray = array[1..1] of PString;
  PLineArray = ^TLineArray;

var
  ScrCols, ScrRows, VisCols: Integer;
  ViewRows, HalfPage: Integer;
  TabRow, StatusRow: Integer;
  Lines: PLineArray;
  LineCap: Integer;
  FileName, MainFile: TFileName;
  SearchStr, ReplaceStr: TFileName;
  CurLine: String;
  CurLineDirty: Boolean;
  CutLines: PLineArray;
  CutCount, CutCap: Integer;
  LastWasCut: Boolean;
  CurRow, CurCol: Integer;
  TopLine, ColOffset: Integer;
  TotalLines: Integer;
  Modified: Boolean;
  StatusMsg: TStatusMsg;
  StatusError: Boolean;
  ErrorRow: Integer;
  Running: Boolean;
  HasIdeRunner: Boolean;
  LastRightWidth: Integer;
  HdrPosDirty: Boolean;

{$ifdef FPC}
function MaxAvail: LongInt;
begin
  MaxAvail := 10000000;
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
    #7:   DecodeCommonKey := evGoto;
    #8:   DecodeCommonKey := evBacksp;
    #9:   DecodeCommonKey := evTab;
    #11:  DecodeCommonKey := evCut;
    #12:  DecodeCommonKey := evOpen;
    #13:  DecodeCommonKey := evEnter;
    #14:  DecodeCommonKey := evFindNext;
    #15:  DecodeCommonKey := evWrite;
    #21:  DecodeCommonKey := evUncut;
    #22:  DecodeCommonKey := evPgDn;
    #23:  DecodeCommonKey := evFind;
    #24:  DecodeCommonKey := evExit;
    #25:  DecodeCommonKey := evPgUp;
    #31:  DecodeCommonKey := evGoto;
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
        #61: Ev := evFindNext;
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
{$ifdef FPC}{$ifdef UNIX}
  WS: TWinSize;
{$endif}{$endif}
begin
{$ifdef FPC}{$ifdef UNIX}
  if FpIOCtl(1, TIOCGWINSZ, Addr(WS)) = 0 then
  begin
    if (WS.ws_col > 0) and (WS.ws_row > 0) then
    begin
      if (WS.ws_col <> ScreenWidth) or (WS.ws_row <> ScreenHeight) then
      begin
        ScreenWidth := WS.ws_col;
        ScreenHeight := WS.ws_row;
        if (WS.ws_col <= 255) and (WS.ws_row <= 255) then
          Window(1, 1, WS.ws_col, WS.ws_row);
      end;
    end;
  end;
{$endif}{$endif}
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
  ViewRows := ScrRows - 3;
  HalfPage := ViewRows div 2;
  if HalfPage < 1 then HalfPage := 1;
  TabRow := ScrRows - 1;
  StatusRow := ScrRows;
  UpdateLayout := True;
end;

procedure HandleEvent(Ev: Integer; Ch: Char);
var
  NeedViewport, NeedRow, Joined, Ok, PrevErr, PrevMod: Boolean;
  Spaces, K, Step, Target, NextEv: Integer;
  PrevStatus: TStatusMsg;
  PrevFile: TFileName;
begin
  if Ev = evNone then Exit;
  NeedViewport := False;
  NeedRow := False;
  PrevStatus := StatusMsg;
  PrevErr := StatusError;
  PrevFile := FileName;
  PrevMod := Modified;

  if (Ev <> evNone) and (Ev <> evCut) then
    LastWasCut := False;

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
    evNew:
      if DoNewFile then
        NeedViewport := True;
    evSaveAs:
      DoSaveAs;
    evOpen:
      if DoOpenFile then
        NeedViewport := True;
    evCompile:
      if HasIdeRunner then DoIdeAction('C');
    evRun:
      if HasIdeRunner then DoIdeAction('R');
    evMainFile:
      if HasIdeRunner then DoMainFile;
    evGoto:
      DoGotoLine;
    evFind:
      DoFind;
    evFindNext:
      DoFindNext;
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

  if (ErrorRow <> 0) and (NeedRow or NeedViewport) then
  begin
    ErrorRow := 0;
    NeedViewport := True;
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
  if (FileName <> PrevFile) or (Modified <> PrevMod) then
    DrawTabBar
  else if not KeyPressed then
    DrawTabPos
  else
    HdrPosDirty := True;
  if not KeyPressed then
  begin
    SetEditorColors;
    PlaceCursor;
    CursorOn;
  end;
end;

procedure InitEditor;
var
  I: Integer;
  Arg, LoadArg: TFileName;
begin
  ScrCols := 0;
  ScrRows := 0;
  UpdateLayout;

  Lines := nil;
  LineCap := 0;
  InitBuffer;
  FileName := '';
  MainFile := '';
  SearchStr := '';
  ReplaceStr := '';
  Running := True;
  HasIdeRunner := False;
  StatusMsg := '';
  StatusError := False;
  ErrorRow := 0;

  LoadArg := '';
  for I := 1 to ParamCount do
  begin
    Arg := ParamStr(I);
    if Arg = '--ide' then
      HasIdeRunner := True
    else if LoadArg = '' then
      LoadArg := Arg;
  end;
  if LoadArg <> '' then
    LoadFile(LoadArg);
  if HasIdeRunner then
    ResumeIdeState;
end;

var
  Ev, IdleTicks: Integer;
  Ch: Char;

begin
{$ifdef FPC}{$ifdef UNIX}
  Write(#27'[?1049h');
{$endif}{$endif}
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
        DrawTabPos;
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
{$ifdef FPC}{$ifdef UNIX}
  Write(#27'[?1049l');
{$endif}{$endif}
end.
