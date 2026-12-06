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
  Count: Integer;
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

procedure DoMainFile;
var
  Name: TFileName;
begin
  Name := MainFile;
  if Name = '' then
    Name := FileName;
  if PromptBox('Main File', 'Main .pas file (blank = current):', Name) then
  begin
    MainFile := TrimSpaces(Name);
    if MainFile = '' then
      StatusMsg := '[ Main file: current ]'
    else
      StatusMsg := '[ Main file: ' + MainFile + ' ]';
    DrawHeader;
  end
  else
    StatusMsg := '[ Cancelled ]';
end;

procedure DoIdeAction(Act: Char);
var
  Req: TIdeRequest;
  BuildSrc: TFileName;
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

  BuildSrc := MainFile;
  if BuildSrc = '' then
    BuildSrc := FileName;

  Req.Act := Act;
  Req.Src := BuildSrc;
  Req.OutBin := ReplaceExt(BuildSrc, BinExt);
  Req.Row := CurRow;
  Req.Col := CurCol;
  if not WriteIdeFile(Req) then
  begin
    StatusMsg := '[ Cannot write PANO.TMP ]';
    Exit;
  end;
  Running := False;
end;

function ReadFirstError(var OutFile: TFileName;
                        var ErrRow, ErrCol: Integer;
                        var ErrMsg: TStatusMsg): Boolean;
var
  T: Text;
  LineS: String;
  Err: Byte;
  Found: Boolean;
begin
  Found := False;
  OutFile := '';
  ErrRow := 0;
  ErrCol := 1;
  ErrMsg := '';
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
        Found := ParseErrorLine(LineS, OutFile, ErrRow, ErrCol, ErrMsg);
    end;
    Close(T);
    Err := IOResult;
  end;
  {$I+}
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

procedure ResumeIdeState;
var
  Req: TIdeRequest;
  ErrSrc: TFileName;
  ErrMsg: TStatusMsg;
  ErrRow, ErrCol: Integer;
  HasErr: Boolean;
begin
  if not ReadIdeFile(Req) then Exit;
  DeleteIfExists(TmpFile);

  if (FileName = '') and (Req.Src <> '') then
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
      GotoPos(ErrRow, ErrCol);
    end
    else
      GotoPos(Req.Row, Req.Col);
    EnsureVisible;

    StatusError := True;
    if HasErr and (ErrMsg <> '') then
      StatusMsg := '[ ' + ErrMsg + ' ]'
    else
      StatusMsg := '[ Build failed ]';
  end
  else if Req.Act = 'OK' then
  begin
    GotoPos(Req.Row, Req.Col);
    EnsureVisible;
    StatusMsg := '[ Built ' + Req.OutBin + ' ]';
  end;
end;

procedure QuitEditor;
begin
  if HasIdeRunner then DeleteIfExists(TmpFile);
  Running := False;
end;

function DoOpenFile: Boolean;
var
  Name: TFileName;
  Ans: Integer;
begin
  if Modified then
  begin
    Ans := ConfirmBox('Unsaved Changes', 'Save modified buffer?');
    if Ans = 1 then
    begin
      if not DoWriteOut then
      begin
        DoOpenFile := False;
        Exit;
      end;
    end
    else if Ans < 0 then
    begin
      StatusMsg := '[ Cancelled ]';
      DoOpenFile := False;
      Exit;
    end;
  end;

  Name := FileName;
  {$ifdef FPC}
  if not OpenFileBox(Name) then
  {$else}
  if not PromptBox('Open File', 'File name:', Name) then
  {$endif}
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

  LoadFile(Name);
  CurRow := 1;
  CurCol := 1;
  TopLine := 1;
  ColOffset := 0;
  DoOpenFile := True;
end;

procedure DoExit;
var
  Ans: Integer;
begin
  if not Modified then
  begin
    QuitEditor;
    Exit;
  end;

  Ans := ConfirmBox('Unsaved Changes', 'Save modified buffer?');
  if Ans = 1 then
  begin
    if DoWriteOut then QuitEditor;
  end
  else if Ans = 0 then
    QuitEditor
  else
    StatusMsg := '[ Cancelled ]';
end;
