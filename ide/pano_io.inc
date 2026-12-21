{ fileio.inc - File loading, WriteOut (^O), and modified-buffer exit prompt }

procedure SanitizeLine(var S: String);
var
  OutS: String;
  I, Spaces, K: Integer;
  C: Char;
begin
  OutS := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if C = #9 then
    begin
      Spaces := 4 - (Length(OutS) mod 4);
      for K := 1 to Spaces do
        if Length(OutS) < 255 then
          OutS := OutS + ' ';
    end
    else if (C >= #32) and (C <= #126) then
    begin
      if Length(OutS) < 255 then
        OutS := OutS + C;
    end;
    if Length(OutS) >= 255 then Break;
  end;
  S := OutS;
end;

function TrimSpaces(S: TFileName): TFileName;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and (S[A] = ' ') do Inc(A);
  while (B >= A) and (S[B] = ' ') do Dec(B);
  if A > B then
    TrimSpaces := ''
  else
    TrimSpaces := Copy(S, A, B - A + 1);
end;

procedure LoadFile(Name: TFileName);
var
  F: Text;
  S: String;
  NumS: String[8];
  MemS: String[12];
  P: PString;
  Err: Byte;
  Count, BoxY, BoxH: Integer;
  Truncated: Boolean;
begin
  FreeAllLines;
  FileName := TrimSpaces(Name);
  if FileName = '' then Exit;

  {$I-}
  Assign(F, FileName);
  Reset(F);
  Err := IOResult;
  {$I+}

  if Err <> 0 then
  begin
    EnsureLineCap(1);
    if Err = ErrFileNotFound then
      StatusMsg := '[ New File ]'
    else
    begin
      Str(Err, NumS);
      StatusMsg := '[ Open error #' + NumS + ' (new buffer) ]';
    end;
    Exit;
  end;

  ShowBusyBox('Loading', FileName, BoxY, BoxH);

  Count := 0;
  Truncated := False;
  while (not Eof(F)) and (Err = 0) do
  begin
    if not EnsureLineCap(Count + 1) then
    begin
      Truncated := True;
      Break;
    end;

    {$I-}
    ReadLn(F, S);
    Err := IOResult;
    {$I+}
    if Err <> 0 then Break;

    SanitizeLine(S);
    if not AllocStr(S, P) then
    begin
      Truncated := True;
      StatusMsg := '[ Out of memory (file truncated) ]';
      Break;
    end;

    Inc(Count);
    Lines^[Count] := P;
  end;

  {$I-}
  Close(F);
  if Err = 0 then Err := IOResult;
  {$I+}

  if Count > 0 then
    TotalLines := Count
  else
  begin
    EnsureLineCap(1);
    TotalLines := 1;
  end;

  CurRow := 1;
  CurCol := 1;
  TopLine := 1;
  ColOffset := 0;
  LoadCurLine;
  Modified := False;
  RestoreBox(BoxY, BoxH);

  if Err <> 0 then
  begin
    Str(Err, NumS);
    StatusMsg := '[ Read error #' + NumS + ' ]';
  end
  else if not Truncated then
  begin
    Str(Count, NumS);
    Str(MemAvailKB, MemS);
    if Count = 1 then
      StatusMsg := '[ Read 1 line, ' + MemS + 'K free ]'
    else
      StatusMsg := '[ Read ' + NumS + ' lines, ' + MemS + 'K free ]';
  end;
end;

function SaveFile(Name: TFileName): Boolean;
var
  F: Text;
  NumS: String[8];
  Err, CloseErr: Byte;
  I: Integer;
begin
  if Name = '' then
  begin
    StatusMsg := '[ Cancelled ]';
    SaveFile := False;
    Exit;
  end;

  if not CommitCurLine then
  begin
    SaveFile := False;
    Exit;
  end;

  {$I-}
  Assign(F, Name);
  Rewrite(F);
  Err := IOResult;
  {$I+}

  if Err = 0 then
  begin
    for I := 1 to TotalLines do
    begin
      {$I-}
      if (Lines = nil) or (Lines^[I] = nil) then
        WriteLn(F, '')
      else
        WriteLn(F, Lines^[I]^);
      Err := IOResult;
      {$I+}
      if Err <> 0 then Break;
    end;

    {$I-}
    Close(F);
    CloseErr := IOResult;
    {$I+}
    if Err = 0 then Err := CloseErr;
  end;

  if Err <> 0 then
  begin
    Str(Err, NumS);
    StatusMsg := '[ Error writing file (#' + NumS + ') ]';
    SaveFile := False;
    Exit;
  end;

  FileName := Name;
  Modified := False;
  Str(TotalLines, NumS);
  if TotalLines = 1 then
    StatusMsg := '[ Wrote 1 line ]'
  else
    StatusMsg := '[ Wrote ' + NumS + ' lines ]';
  SaveFile := True;
end;

function DoSaveAs: Boolean;
var
  Name: TFileName;
begin
  Name := FileName;
  if not PromptBox('Save As', 'File name:', Name) then
  begin
    StatusMsg := '[ Cancelled ]';
    DoSaveAs := False;
    Exit;
  end;
  Name := TrimSpaces(Name);
  if Name = '' then
  begin
    StatusMsg := '[ Cancelled ]';
    DoSaveAs := False;
    Exit;
  end;
  DoSaveAs := SaveFile(Name);
end;

function DoWriteOut: Boolean;
begin
  if FileName <> '' then
    DoWriteOut := SaveFile(FileName)
  else
    DoWriteOut := DoSaveAs;
end;

procedure DoSetMainFile;
var
  Picked: TFileName;
  Res: Integer;
begin
  Res := SelectFileBoxEx('Set Main', 'None', Picked);
  if Res = 1 then
  begin
    MainFile := Picked;
    StatusMsg := '[ Main file: ' + BaseFileName(MainFile) + ' ]';
  end
  else if Res = 2 then
  begin
    MainFile := '';
    StatusMsg := '[ Main file cleared ]';
  end;
end;

procedure DoRunParams;
begin
  if not PromptBox('Parameters', 'Program arguments:', RunArgs) then Exit;
  if RunArgs <> '' then
    StatusMsg := '[ Parameters: ' + RunArgs + ' ]'
  else
    StatusMsg := '[ Parameters cleared ]';
end;

procedure BuildIdeRequest(Act: String; var Req: TIdeRequest);
var
  BuildSrc: TFileName;
begin
  BuildSrc := MainFile;
  if BuildSrc = '' then
    BuildSrc := FileName;
  Req.Act := Act;
  Req.Src := BuildSrc;
  if BuildSrc <> '' then
    Req.OutBin := ReplaceExt(BuildSrc, ExeExt)
  else
    Req.OutBin := '';
  Req.Row := CurRow;
  Req.Col := CurCol;
  Req.Args := RunArgs;
  Req.EditFile := FileName;
  Req.MainFile := MainFile;
  Req.Search := SearchStr;
  Req.Repl := ReplaceStr;
end;

procedure DoIdeAction(Act: Char);
var
  Req: TIdeRequest;
{$ifndef FPC}
  Ir4File, Sidecar, Params, PanoArgs: String;
{$endif}
begin
  if FileName = '' then
  begin
    if not DoWriteOut then Exit;
  end
  else if Modified then
  begin
    if not SaveFile(FileName) then Exit;
  end
  else if not CommitCurLine then
    Exit;

  BuildIdeRequest(Act, Req);
  WriteIdeFile(Req);
{$ifndef FPC}
  DeleteFile(Req.OutBin);
  if HasBinSidecar then
  begin
    Sidecar := ReplaceExt(Req.Src, '.BIN');
    DeleteFile(Sidecar);
  end;
  DeleteFile(ErrFile);

  ChainBegin;
  if HasExt(Req.Src, '.pas') then
  begin
    Ir4File := ReplaceExt(Req.Src, '.i4g');
    DeleteFile(Ir4File);
    ChainPastaParams(Req.Src, Params);
    ChainStep('R', ToolDir + PastaTool, Params);
    ChainIr4cParams(Ir4File, Req.OutBin, Params);
    ChainStep('R', ToolDir + Ir4cTool, Params);
  end
  else
  begin
    ChainIr4cParams(Req.Src, Req.OutBin, Params);
    ChainStep('R', ToolDir + Ir4cTool, Params);
  end;

  if Act = 'R' then
  begin
    ChainStep('R', Req.OutBin, Req.Args);
    ChainStep('W', '', '');
  end
  else if WaitAfterCompile then
    ChainStep('W', '', '');

  PanoArgs := '--ide';
  if WaitAfterCompile then AppendLit(PanoArgs, ' --wait');
  if Req.Src <> '' then
  begin
    AppendLit(PanoArgs, ' ');
    AppendVar(PanoArgs, Req.Src);
  end;
  ChainStep('A', ToolDir + PanoTool, PanoArgs);
  ChainCommit;
{$endif}
  Running := False;
end;

function ReadFirstError(var OutFile: TFileName;
                        var ErrRow, ErrCol: Integer;
                        var ErrMsg: TStatusMsg): Boolean;
var
  T: Text;
  LineS: String;
  FallbackMsg: TStatusMsg;
  Err: Byte;
  Found: Boolean;
begin
  Found := False;
  OutFile := '';
  ErrRow := 0;
  ErrCol := 1;
  ErrMsg := '';
  FallbackMsg := '';
  {$I-}
  Assign(T, ErrFile);
  Reset(T);
  Err := IOResult;
  if Err = 0 then
  begin
    while (not Eof(T)) and (Err = 0) do
    begin
      ReadLn(T, LineS);
      Err := IOResult;
      if (Err = 0) and (not Found) and (LineS <> '') then
      begin
        if FallbackMsg = '' then
          FallbackMsg := Copy(LineS, 1, 76);
        Found := ParseErrorLine(LineS, OutFile, ErrRow, ErrCol, ErrMsg);
      end;
    end;
    Close(T);
    Err := IOResult;
  end;
  {$I+}
  if (not Found) and (FallbackMsg <> '') then
  begin
    ErrMsg := FallbackMsg;
    Found := True;
  end;
  ReadFirstError := Found;
end;

procedure GotoPos(R, C: Integer);
begin
  if TotalLines < 1 then Exit;
  if R < 1 then R := 1;
  if R > TotalLines then R := TotalLines;
  if C < 1 then C := 1;
  if MoveToRow(R) then
  begin
    CurCol := C;
    ClampCol;
  end;
end;

procedure DoGotoLine;
var
  NumS: TFileName;
  Target, Code: Integer;
begin
  NumS := '';
  if not PromptBox('Goto Line', 'Line number:', NumS) then
  begin
    StatusMsg := '[ Cancelled ]';
    Exit;
  end;
  Val(TrimSpaces(NumS), Target, Code);
  if (Code <> 0) or (Target < 1) then
  begin
    StatusError := True;
    StatusMsg := '[ Invalid line number ]';
    Exit;
  end;
  StatusError := False;
  StatusMsg := '';
  GotoPos(Target, 1);
end;

function FindMatch(StartRow, StartCol: Integer; Wrap: Boolean;
                   var OutRow, OutCol: Integer): Boolean;
var
  Row, Col, P, EndRow: Integer;
  RowS: String;

  function CheckRow(R, C: Integer): Boolean;
  begin
    if R = CurRow then
      RowS := CurLine
    else if (Lines <> nil) and (Lines^[R] <> nil) then
      RowS := Lines^[R]^
    else
      RowS := '';
    if C < 1 then C := 1;
    if C <= Length(RowS) - Length(SearchStr) + 1 then
    begin
      if C = 1 then
        P := Pos(SearchStr, RowS)
      else
      begin
        P := Pos(SearchStr, Copy(RowS, C, Length(RowS) - C + 1));
        if P > 0 then P := C + P - 1;
      end;
      if P > 0 then
      begin
        OutRow := R;
        OutCol := P;
        CheckRow := True;
        Exit;
      end;
    end;
    CheckRow := False;
  end;

begin
  FindMatch := False;
  if (SearchStr = '') or (TotalLines < 1) then Exit;
  if StartRow < 1 then StartRow := 1;
  if StartRow > TotalLines then StartRow := TotalLines;

  for Row := StartRow to TotalLines do
  begin
    if Row = StartRow then Col := StartCol else Col := 1;
    if CheckRow(Row, Col) then
    begin
      FindMatch := True;
      Exit;
    end;
  end;

  if Wrap then
  begin
    EndRow := StartRow;
    for Row := 1 to EndRow do
      if CheckRow(Row, 1) then
      begin
        FindMatch := True;
        Exit;
      end;
  end;
end;

procedure RunReplaceLoop(MR, MC: Integer);
var
  Count, Ev, NextCol: Integer;
  All, DoRep: Boolean;
  Ch, UpCh: Char;
  NumS: String[8];
begin
  Count := 0;
  All := False;
  while True do
  begin
    GotoPos(MR, MC);
    if EnsureVisible then
      DrawViewport;

    if not All then
    begin
      StatusError := False;
      StatusMsg := 'Replace? (Y)es (N)o (A)ll (Esc)';
      CursorOff;
      DrawStatus;
      SetEditorColors;
      PlaceCursor;
      CursorOn;

      DoRep := False;
      while True do
      begin
        Ev := ReadKeyEvent(Ch);
        if (Ev = evEsc) or (Ev = evCancel) then
        begin
          Str(Count, NumS);
          StatusError := False;
          StatusMsg := '[ Replaced ' + NumS + ' ]';
          Exit;
        end
        else if Ev = evChar then
        begin
          UpCh := UpCase(Ch);
          if UpCh = 'Y' then begin DoRep := True; Break; end
          else if UpCh = 'N' then begin DoRep := False; Break; end
          else if UpCh = 'A' then begin All := True; DoRep := True; Break; end
          else if UpCh = 'C' then
          begin
            Str(Count, NumS);
            StatusError := False;
            StatusMsg := '[ Replaced ' + NumS + ' ]';
            Exit;
          end;
        end;
      end;
    end
    else
      DoRep := True;

    if DoRep then
    begin
      if Length(CurLine) - Length(SearchStr) + Length(ReplaceStr) > 255 then
      begin
        StatusError := True;
        StatusMsg := '[ Line would exceed 255 chars ]';
        Exit;
      end;
      Delete(CurLine, MC, Length(SearchStr));
      Insert(ReplaceStr, CurLine, MC);
      CurLineDirty := True;
      Modified := True;
      Inc(Count);
      CursorOff;
      DrawViewportRow(ViewTop + (CurRow - TopLine), CurRow);
      NextCol := MC + Length(ReplaceStr);
    end
    else
      NextCol := MC + 1;

    if not FindMatch(MR, NextCol, False, MR, MC) then
      Break;
  end;

  Str(Count, NumS);
  StatusError := False;
  StatusMsg := '[ Replaced ' + NumS + ' ]';
end;

procedure DoFind;
var
  Btn, MR, MC: Integer;
  WantReplace: Boolean;
begin
  Btn := PromptBoxEx('Find', 'Search for:', 'Find', 'Replace', SearchStr);
  if Btn = 0 then
  begin
    StatusMsg := '[ Cancelled ]';
    Exit;
  end;

  WantReplace := (Btn = 2);

  if SearchStr = '' then Exit;

  if not FindMatch(CurRow, CurCol + 1, not WantReplace, MR, MC) then
  begin
    if WantReplace and FindMatch(CurRow, CurCol, False, MR, MC) then
    begin
      { matched right at cursor }
    end
    else
    begin
      StatusError := True;
      StatusMsg := '[ Not found ]';
      Exit;
    end;
  end;

  StatusError := False;
  if not WantReplace then
  begin
    StatusMsg := '';
    GotoPos(MR, MC);
    Exit;
  end;

  if not PromptBox('Replace', 'Replace with:', ReplaceStr) then
  begin
    StatusMsg := '[ Cancelled ]';
    Exit;
  end;
  RunReplaceLoop(MR, MC);
end;

procedure DoFindNext;
var
  MR, MC: Integer;
begin
  if SearchStr = '' then
  begin
    DoFind;
    Exit;
  end;
  if not FindMatch(CurRow, CurCol + 1, True, MR, MC) then
  begin
    StatusError := True;
    StatusMsg := '[ Not found ]';
    Exit;
  end;
  StatusError := False;
  StatusMsg := '';
  GotoPos(MR, MC);
end;

procedure ResumeIdeState(LoadArg: TFileName);
var
  Req: TIdeRequest;
  ErrSrc: TFileName;
  ErrMsg: TStatusMsg;
  ErrRow, ErrCol: Integer;
  HasErr: Boolean;
{$ifndef FPC}
  CRes: TChainResult;
  CI: Integer;
  AnyErr: Boolean;
{$endif}
begin
  if not ReadIdeFile(Req) then Exit;

{$ifndef FPC}
  if ((Req.Act = 'C') or (Req.Act = 'R')) and
     ChainReadResults(CRes) then
  begin
    AnyErr := False;
    for CI := 1 to CRes.Count do
      if CRes.ExitCode[CI] <> 0 then
        AnyErr := True;
    if AnyErr then
      Req.Act := 'ERR'
    else
      Req.Act := 'OK';
  end;
{$endif}

  RunArgs := Req.Args;
  SearchStr := Req.Search;
  ReplaceStr := Req.Repl;

  if (Req.Act = 'ERR') or (Req.Act = 'OK') then
  begin
    MainFile := Req.MainFile;
    if (FileName = '') and (Req.EditFile <> '') then
      LoadFile(Req.EditFile)
    else if (FileName = '') and (Req.Src <> '') then
      LoadFile(Req.Src);

    if Req.Act = 'ERR' then
    begin
      HasErr := ReadFirstError(ErrSrc, ErrRow, ErrCol, ErrMsg);
      if HasErr and (ErrRow > 0) then
      begin
        if (ErrSrc <> '') and (ErrSrc <> Req.Src) then
          MainFile := Req.Src;
        if (ErrSrc <> '') and (ErrSrc <> FileName) then
          LoadFile(ErrSrc);
        ErrorRow := ErrRow;
        GotoPos(ErrRow, ErrCol);
      end
      else
      begin
        if (Req.EditFile <> '') and (Req.EditFile <> FileName) then
          LoadFile(Req.EditFile);
        GotoPos(Req.Row, Req.Col);
      end;
      EnsureVisible;

      StatusError := True;
      if HasErr and (ErrMsg <> '') then
        StatusMsg := '[ ' + ErrMsg + ' ]'
      else
        StatusMsg := '[ Build failed ]';
    end
    else
    begin
      if (Req.EditFile <> '') and (Req.EditFile <> FileName) then
        LoadFile(Req.EditFile);
      GotoPos(Req.Row, Req.Col);
      EnsureVisible;
      StatusMsg := '[ Built ' + Req.OutBin + ' ]';
    end;

    Req.Act := 'NONE';
    WriteIdeFile(Req);
  end
  else if Req.Act = 'NONE' then
  begin
    if (FileName = '') and (LoadArg = '') then
    begin
      MainFile := Req.MainFile;
      if Req.EditFile <> '' then
        LoadFile(Req.EditFile)
      else if Req.Src <> '' then
        LoadFile(Req.Src);
      if FileName <> '' then
      begin
        GotoPos(Req.Row, Req.Col);
        EnsureVisible;
      end;
    end
    else if FileName = Req.EditFile then
    begin
      MainFile := Req.MainFile;
      GotoPos(Req.Row, Req.Col);
      EnsureVisible;
    end;
  end;
end;

procedure QuitEditor;
var
  Req: TIdeRequest;
begin
  if HasIdeRunner then
  begin
    BuildIdeRequest('NONE', Req);
    WriteIdeFile(Req);
  end;
  Running := False;
end;

function ConfirmDiscard: Boolean;
var
  Ans: Integer;
  Name: TFileName;
begin
  if not Modified then
  begin
    ConfirmDiscard := True;
    Exit;
  end;

  if FileName = '' then
  begin
    Name := '';
    while True do
    begin
      Ans := PromptBoxEx('Unsaved Changes', 'Save as:', 'Save', 'Discard', Name);
      if Ans = 0 then
      begin
        StatusMsg := '[ Cancelled ]';
        ConfirmDiscard := False;
        Exit;
      end
      else if Ans = 2 then
      begin
        ConfirmDiscard := True;
        Exit;
      end;
      Name := TrimSpaces(Name);
      if Name <> '' then
      begin
        ConfirmDiscard := SaveFile(Name);
        Exit;
      end;
    end;
  end;

  Ans := ConfirmBox('Unsaved Changes', 'Save modified buffer?');
  if Ans = 1 then
    ConfirmDiscard := SaveFile(FileName)
  else if Ans = 0 then
    ConfirmDiscard := True
  else
  begin
    StatusMsg := '[ Cancelled ]';
    ConfirmDiscard := False;
  end;
end;

function DoNewFile: Boolean;
begin
  if not ConfirmDiscard then
  begin
    DoNewFile := False;
    Exit;
  end;
  FreeAllLines;
  EnsureLineCap(1);
  FileName := '';
  StatusError := False;
  StatusMsg := '';
  DoNewFile := True;
end;

procedure ChainTela(SpriteName: String);
var
  Req: TIdeRequest;
  PanoArgs: String;
begin
{$ifndef FPC}
  BuildIdeRequest('NONE', Req);
  WriteIdeFile(Req);
  ChainBegin;
  ChainStep('R', ToolDir + TelaTool, SpriteName);
  PanoArgs := '--ide';
  if WaitAfterCompile then AppendLit(PanoArgs, ' --wait');
  if FileName <> '' then
  begin
    AppendLit(PanoArgs, ' ');
    AppendVar(PanoArgs, FileName);
  end;
  ChainStep('A', ToolDir + PanoTool, PanoArgs);
  ChainCommit;
  Running := False;
{$endif}
end;

procedure DoNewSprite;
begin
  if not ConfirmDiscard then Exit;
  ChainTela('');
end;

function DoOpenFile: Boolean;
var
  Name: TFileName;
begin
  if not ConfirmDiscard then
  begin
    DoOpenFile := False;
    Exit;
  end;

  Name := FileName;
  if not OpenFileBox(Name) then
  begin
    StatusMsg := '[ Cancelled ]';
    DoOpenFile := False;
    Exit;
  end;

  if TrimSpaces(Name) = '' then
  begin
    DoOpenFile := False;
    Exit;
  end;

{$ifndef FPC}
  if HasIdeRunner and HasExt(Name, '.tga') then
  begin
    ChainTela(Name);
    DoOpenFile := False;
    Exit;
  end;
{$endif}

  LoadFile(Name);
  CurRow := 1;
  CurCol := 1;
  TopLine := 1;
  ColOffset := 0;
  DoOpenFile := True;
end;

procedure DoExit;
begin
  if ConfirmDiscard then
    QuitEditor;
end;
