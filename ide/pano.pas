program Pano;

{$A+,U-}

{$ifdef FPC}
uses Crt, SysUtils, Dos{$ifdef UNIX}, BaseUnix, TermIO{$endif};
{$else}
{$i dos.pas}
{$i sysutils.pas}
{$i mouse.pas}
{$endif}

{$i handoff.inc}
{$ifndef FPC}
{$i common.inc}
{$i chain.inc}
{$endif}

const
  InitLineCap = 64;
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
  evSaveAs   = 24;
  evGoto     = 25;
  evFind     = 26;
  evFindNext = 27;
  evNew      = 28;
  evMouse    = 29;
  evSetMain  = 30;
  evParams   = 31;
  evAbout    = 32;
  evNewSprite = 33;

type
  PString = ^String;
  TLineArray = array[1..1] of PString;
  PLineArray = ^TLineArray;

var
  ScrCols, ScrRows, VisCols: Integer;
  ViewTop, ViewRows, HalfPage: Integer;
  StatusRow: Integer;
  Lines: PLineArray;
  LineCap: Integer;
  FileName, MainFile, RunArgs: TFileName;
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
  HasHybridUi: Boolean;
  WaitAfterCompile: Boolean;
  HasMouse: Boolean;
  LastRightWidth: Integer;
  HdrPosDirty: Boolean;

{$ifdef FPC}
const
  MouseLeftButton = 1;
  MouseActionDown = 1;

type
  TMouseEvent = record
    Buttons, X, Y, Action: Integer;
  end;

function DetectMouse: Byte;
begin
  DetectMouse := 0;
end;

procedure InitMouse;
begin
end;

procedure DoneMouse;
begin
end;

procedure GetMouseEvent(var MouseEvent: TMouseEvent);
begin
  MouseEvent.Buttons := 0;
  MouseEvent.X := -1;
  MouseEvent.Y := -1;
  MouseEvent.Action := 0;
end;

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
    #2:   DecodeCommonKey := evCompile;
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
    #18:  DecodeCommonKey := evRun;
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

function DecodeMenuAction(ModCh, KeyCh: Char): Integer;
begin
  if ModCh = '^' then
    DecodeMenuAction := DecodeCommonKey(Chr(Ord(KeyCh) and $1F))
  else if ModCh = '.' then
  begin
    case KeyCh of
      'N': DecodeMenuAction := evNew;
      'T': DecodeMenuAction := evNewSprite;
      'A': DecodeMenuAction := evSaveAs;
      'P': DecodeMenuAction := evParams;
      'S': DecodeMenuAction := evSetMain;
      '?': DecodeMenuAction := evAbout;
    else
      DecodeMenuAction := evNone;
    end;
  end
  else
    DecodeMenuAction := evNone;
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
        #96: Ev := evMouse;
        #97: Ev := evMouse;
      else
        Ev := evNone;
      end;
    end
    else if Ch = #27 then
    begin
      if KeyPressed then
      begin
        Ch := ReadKey;
        if (Ch = '.') and KeyPressed then
        begin
          Ch := ReadKey;
          Ev := DecodeMenuAction('.', Ch);
        end
        else
          Ev := evEsc;
      end
      else
        Ev := evEsc;
    end
    else
      Ev := DecodeCommonKey(Ch);
  until Ev <> evNone;
  ReadKeyEvent := Ev;
end;

function HasFileExt(Name: TFileName; Ext: String): Boolean;
var
  I, LN, LE: Integer;
begin
  LN := Length(Name);
  LE := Length(Ext);
  if LN < LE then
  begin
    HasFileExt := False;
    Exit;
  end;
  for I := 1 to LE do
    if UpCase(Name[LN - LE + I]) <> UpCase(Ext[I]) then
    begin
      HasFileExt := False;
      Exit;
    end;
  HasFileExt := True;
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
  if HasHybridUi then
  begin
    ViewTop := 1;
    ViewRows := ScrRows - 1;
    StatusRow := ScrRows;
  end
  else
  begin
    ViewTop := 2;
    ViewRows := ScrRows - ViewTop;
    StatusRow := ScrRows;
  end;
  HalfPage := ViewRows div 2;
  if HalfPage < 1 then HalfPage := 1;
  UpdateLayout := True;
end;

procedure HandleEvent(Ev: Integer; Ch: Char);
var
  NeedViewport, NeedRow, Joined, Ok, PrevErr, PrevMod: Boolean;
  Spaces, K, Step, Target, NextEv, SX, SY, MenuIdx, MaxTop, DirtyFrom, FromRow,
  OldTop, OldColOff, Delta, I: Integer;
  PrevStatus: TStatusMsg;
  PrevFile, PrevMain: TFileName;
  MEv: TMouseEvent;
begin
  if Ev = evNone then Exit;
  NeedViewport := False;
  NeedRow := False;
  DirtyFrom := 0;
  PrevStatus := StatusMsg;
  PrevErr := StatusError;
  PrevFile := FileName;
  PrevMain := MainFile;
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
      begin
        NeedViewport := True;
        DirtyFrom := CurRow - 1;
      end;
    evBacksp, evDel:
      begin
        if Ev = evBacksp then
          Ok := DeleteCharBefore(Joined)
        else
          Ok := DeleteCharAt(Joined);
        if Ok then
        begin
          if Joined then
          begin
            NeedViewport := True;
            DirtyFrom := CurRow;
          end
          else
            NeedRow := True;
        end;
      end;
    evCut:
      begin
        CutCurrentLine;
        NeedViewport := True;
        DirtyFrom := CurRow;
      end;
    evUncut:
      if UncutLine then
        NeedViewport := True;
    evWrite:
      DoWriteOut;
    evNew:
      if DoNewFile then
        NeedViewport := True;
    evNewSprite:
      if HasIdeRunner then DoNewSprite;
    evSaveAs:
      DoSaveAs;
    evOpen:
      if DoOpenFile then
        NeedViewport := True;
    evCompile:
      if HasIdeRunner then DoIdeAction('C');
    evRun:
      if HasIdeRunner then DoIdeAction('R');
    evSetMain:
      if HasIdeRunner then DoSetMainFile;
    evParams:
      if HasIdeRunner then DoRunParams;
    evAbout:
      AboutBox;
    evGoto:
      DoGotoLine;
    evFind:
      DoFind;
    evFindNext:
      DoFindNext;
    evEsc:
      if not HasHybridUi then
      begin
        NextEv := RunMenu(0);
        if NextEv <> evNone then
        begin
          HandleEvent(NextEv, #0);
          Exit;
        end;
      end;
    evMouse:
      begin
        GetMouseEvent(MEv);
        if (MEv.Action = MouseActionDown) and ((MEv.Buttons and MouseLeftButton) <> 0) then
        begin
          SX := MEv.X + 1;
          SY := MEv.Y + 1;
          if (not HasHybridUi) and (SY = 1) then
          begin
            if (SX >= ScrCols - 3) and (SX <= ScrCols) then
            begin
              if TopLine > 1 then
              begin
                Dec(TopLine, ViewRows);
                if TopLine < 1 then TopLine := 1;
                if CurRow >= TopLine + ViewRows then
                  if MoveToRow(TopLine + ViewRows - 1) then ClampCol;
                NeedViewport := True;
              end;
            end
            else
            begin
              MenuIdx := MenuAtCol(SX);
              if MenuIdx >= 0 then
              begin
                NextEv := RunMenu(MenuIdx);
                if NextEv <> evNone then
                begin
                  HandleEvent(NextEv, #0);
                  Exit;
                end;
              end;
            end;
          end
          else if (not HasHybridUi) and (SY = StatusRow) then
          begin
            if (SX >= VisCols - 3) and (SX <= ScrCols) then
            begin
              MaxTop := TotalLines - ViewRows + 1;
              if MaxTop < 1 then MaxTop := 1;
              if TopLine < MaxTop then
              begin
                Inc(TopLine, ViewRows);
                if TopLine > MaxTop then TopLine := MaxTop;
                if CurRow < TopLine then
                  if MoveToRow(TopLine) then ClampCol;
                NeedViewport := True;
              end;
            end;
          end
          else if (SY >= ViewTop) and (SY <= ViewTop + ViewRows - 1) then
          begin
            Target := TopLine + (SY - ViewTop);
            if Target < 1 then Target := 1;
            if Target > TotalLines then Target := TotalLines;
            if MoveToRow(Target) then
            begin
              CurCol := ColOffset + SX;
              ClampCol;
            end;
          end;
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
    DirtyFrom := 1;
  end;

  OldTop := TopLine;
  OldColOff := ColOffset;
  if EnsureVisible then
  begin
    Delta := TopLine - OldTop;
    if (not NeedViewport) and HasHybridUi and (ColOffset = OldColOff) and
       (ErrorRow = 0) and (Delta <> 0) and
       (Delta > -ViewRows) and (Delta < ViewRows) then
    begin
      CursorOff;
      if Delta > 0 then
      begin
        Write(#27'[', Delta, 'S');
        DrawViewportFrom(ViewTop + ViewRows - Delta);
      end
      else
      begin
        Write(#27'[', -Delta, 'T');
        for I := ViewTop to ViewTop + (-Delta) - 1 do
          DrawViewportRow(I, TopLine + (I - ViewTop));
      end;
    end
    else
    begin
      NeedViewport := True;
      DirtyFrom := 1;
    end;
  end;

  CursorOff;
  if NeedViewport then
  begin
    if DirtyFrom < TopLine then
      FromRow := ViewTop
    else
      FromRow := ViewTop + (DirtyFrom - TopLine);
    if FromRow < ViewTop then FromRow := ViewTop;
    DrawViewportFrom(FromRow);
  end
  else if NeedRow then
    DrawViewportRow(ViewTop + (CurRow - TopLine), CurRow);
  if (FileName <> PrevFile) or (MainFile <> PrevMain) or (Modified <> PrevMod) then
    DrawHeader;
  if (StatusMsg <> PrevStatus) or (StatusError <> PrevErr) then
    DrawStatus
  else if not KeyPressed then
    DrawStatusPos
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
  HasIdeRunner := False;
  HasHybridUi := False;
  WaitAfterCompile := False;
  LoadArg := '';
{$ifndef FPC}
  InitTargetConfig;
{$endif}
  for I := 1 to ParamCount do
  begin
    Arg := ParamStr(I);
    if Arg = '--ide' then
      HasIdeRunner := True
    else if Arg = '--hybrid' then
      HasHybridUi := True
    else if Arg = '--wait' then
      WaitAfterCompile := True
    else if LoadArg = '' then
      LoadArg := Arg;
  end;

  ScrCols := 0;
  ScrRows := 0;
  UpdateLayout;

  Lines := nil;
  LineCap := 0;
  InitBuffer;
  FileName := '';
  MainFile := '';
  RunArgs := '';
  SearchStr := '';
  ReplaceStr := '';
  Running := True;
  HasMouse := DetectMouse > 0;
  if HasMouse then InitMouse;
  if HasHybridUi then
    StatusMsg := ''
  else
    StatusMsg := '[ Esc: Menu ]';
  StatusError := False;
  ErrorRow := 0;
  LastRightWidth := 0;
  HdrPosDirty := False;

  if HasIdeRunner then
    ResumeIdeState(LoadArg);
  if (FileName = '') and (LoadArg = '') and HasIdeRunner then
  begin
{$ifdef FPC}
    if FileExists('examples/hello.pas') then
      LoadArg := 'examples/hello.pas';
{$else}
    if FileExists(RootDir + 'examples/hello.pas') then
      LoadArg := RootDir + 'examples/hello.pas';
{$endif}
  end;
  if (FileName = '') and (LoadArg <> '') then
  begin
    LoadFile(LoadArg);
    if (not HasHybridUi) and (not StatusError) and
       (Length(StatusMsg) > 2) and (StatusMsg[Length(StatusMsg)] = ']') then
      StatusMsg := Copy(StatusMsg, 1, Length(StatusMsg) - 2) + ', Esc: Menu ]';
  end;
end;

var
  Ev, IdleTicks: Integer;
  Ch: Char;

begin
{$ifdef FPC}{$ifdef UNIX}
  Write(#27'[?1049h');
{$endif}{$endif}
  InitEditor;
  RegisterHostMenus;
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
  ClearHostMenus;
  if HasMouse then DoneMouse;
  FreeAllLines;
  TextColor(White);
  TextBackground(Black);
  ClrScr;
  CursorOn;
{$ifdef FPC}{$ifdef UNIX}
  Write(#27'[?1049l');
{$endif}{$endif}
end.
