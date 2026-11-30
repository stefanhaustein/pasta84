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

function MemAvailKB: Integer; external 'pas_memavail_kb';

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
    if Count >= MaxLines then
    begin
      Truncated := True;
      StatusMsg := '[ File truncated at line limit ]';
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
    Lines[Count] := P;
  end;

  {$I-}
  Close(F);
  if Err = 0 then Err := IOResult;
  {$I+}

  if Count > 0 then
    TotalLines := Count
  else
    TotalLines := 1;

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

function PromptLine(Prompt: String; var Value: TFileName): Boolean;
var
  Ch: Char;
  Ev, MaxLen, VisStart, PromptLen: Integer;
begin
  PromptLen := Length(Prompt);
  MaxLen := VisCols - 1 - PromptLen;
  if MaxLen < 1 then MaxLen := 1;

  while True do
  begin
    CursorOff;
    GotoXY(1, StatusRow);
    SetChromeColors;
    Write(Prompt);
    SetBarColors;
    if Length(Value) > MaxLen then
      VisStart := Length(Value) - MaxLen + 1
    else
      VisStart := 1;
    Write(' ', Copy(Value, VisStart, MaxLen));
    ClrEol;
    GotoXY(PromptLen + 2 + (Length(Value) - VisStart + 1), StatusRow);
    CursorOn;

    Ev := ReadKeyEvent(Ch);
    if (Ev = evEsc) or (Ev = evExit) or (Ev = evCancel) then
    begin
      PromptLine := False;
      Exit;
    end
    else if Ev = evEnter then
    begin
      PromptLine := True;
      Exit;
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
      if Lines[I] = nil then
        WriteLn(F, '')
      else
        WriteLn(F, Lines[I]^);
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

function DoWriteOut: Boolean;
var
  Name: TFileName;
begin
  Name := FileName;
  if not PromptLine('File Name to Write:', Name) then
  begin
    StatusMsg := '[ Cancelled ]';
    DoWriteOut := False;
    Exit;
  end;
  Name := TrimSpaces(Name);
  if Name = '' then
  begin
    StatusMsg := '[ Cancelled ]';
    DoWriteOut := False;
    Exit;
  end;
  DoWriteOut := SaveFile(Name);
end;

procedure DoIdeAction(Act: Char);
var
  Req: TIdeRequest;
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

  Req.Act := Act;
  Req.Src := FileName;
  Req.OutBin := ReplaceExt(FileName, BinExt);
  Req.Row := CurRow;
  Req.Col := CurCol;
  if not WriteIdeFile(Req) then
  begin
    StatusMsg := '[ Cannot write PANO.TMP ]';
    Exit;
  end;
  Running := False;
end;

function ParseErrorLine(S: String; var ErrFile: TFileName;
                        var ErrRow, ErrCol: Integer;
                        var ErrMsg: TStatusMsg): Boolean;
var
  LP, Comma, RP, Code: Integer;
  NumS: String[8];
begin
  ParseErrorLine := False;

  { PASTA/80 format: *** Error at <file>(<line>,<col>): <msg> }
  if Copy(S, 1, 13) = '*** Error at ' then
  begin
    Delete(S, 1, 13);
    LP := Pos('(', S);
    if LP = 0 then Exit;
    ErrFile := Copy(S, 1, LP - 1);
    Delete(S, 1, LP);

    Comma := Pos(',', S);
    if Comma = 0 then Exit;
    NumS := Copy(S, 1, Comma - 1);
    Val(NumS, ErrRow, Code);
    if Code <> 0 then ErrRow := 1;
    Delete(S, 1, Comma);

    RP := Pos('): ', S);
    if RP = 0 then Exit;
    NumS := Copy(S, 1, RP - 1);
    Val(NumS, ErrCol, Code);
    if Code <> 0 then ErrCol := 1;
    Delete(S, 1, RP + 2);

    ErrMsg := Copy(S, 1, 76);
    ParseErrorLine := True;
    Exit;
  end;

  { PASTA/80 locationless format: *** Error: <msg> }
  if Copy(S, 1, 11) = '*** Error: ' then
  begin
    ErrFile := '';
    ErrRow := 0;
    ErrCol := 0;
    ErrMsg := Copy(S, 12, 76);
    ParseErrorLine := True;
  end;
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
    EnsureVisible;
  end;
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
      if (ErrSrc <> '') and (ErrSrc <> FileName) then
        LoadFile(ErrSrc);
      GotoPos(ErrRow, ErrCol);
    end
    else
      GotoPos(Req.Row, Req.Col);

    StatusError := True;
    if HasErr and (ErrMsg <> '') then
      StatusMsg := '[ ' + ErrMsg + ' ]'
    else
      StatusMsg := '[ Build failed ]';
  end
  else if Req.Act = 'OK' then
  begin
    GotoPos(Req.Row, Req.Col);
    StatusMsg := '[ Built ' + Req.OutBin + ' ]';
  end;
end;

procedure DoExit;
var
  Ch: Char;
  Ev: Integer;
begin
  if not Modified then
  begin
    if HasIdeRunner then DeleteIfExists(TmpFile);
    Running := False;
    Exit;
  end;

  CursorOff;
  GotoXY(1, StatusRow);
  SetChromeColors;
  Write('Save modified buffer? (Y/N/ESC)');
  SetBarColors;
  Write(' ');
  ClrEol;
  CursorOn;

  while True do
  begin
    Ev := ReadKeyEvent(Ch);
    if (Ev = evChar) and (UpCase(Ch) = 'Y') then
    begin
      if DoWriteOut then
      begin
        if HasIdeRunner then DeleteIfExists(TmpFile);
        Running := False;
      end;
      Exit;
    end
    else if (Ev = evChar) and (UpCase(Ch) = 'N') then
    begin
      if HasIdeRunner then DeleteIfExists(TmpFile);
      Running := False;
      Exit;
    end
    else if (Ev = evEsc) or (Ev = evCancel) or
            ((Ev = evChar) and (UpCase(Ch) = 'C')) then
    begin
      StatusMsg := '[ Cancelled ]';
      Exit;
    end;
  end;
end;
