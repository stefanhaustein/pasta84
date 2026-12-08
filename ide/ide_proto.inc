{ ide_proto.inc - Shared PANO.TMP / PANO.ERR protocol and filename helpers }

const
  TmpFile = 'PANO.TMP';
  ErrFile = 'PANO.ERR';
{$ifdef SYS_X16GS}
  BinExt          = '.PRG';
  HasUpperSidecar = True;
{$else}
  {$ifdef SYS_CPM}
    BinExt          = '.com';
    HasUpperSidecar = False;
  {$else}
    {$ifdef SYS_AMIGA}
      BinExt          = '';
      HasUpperSidecar = False;
    {$else}
      {$ifdef SYS_WEB}
        BinExt          = '.bc';
        HasUpperSidecar = False;
      {$else}
        BinExt          = '.bin';
        HasUpperSidecar = False;
      {$endif}
    {$endif}
  {$endif}
{$endif}

type
  TFileName   = String[64];
  TStatusMsg  = String[80];
  TIdeRequest = record
    Act: String[15];
    Src: TFileName;
    OutBin: TFileName;
    Row: Integer;
    Col: Integer;
  end;

function FileExists(Name: String): Boolean;
var
  T: Text;
  Err: Byte;
begin
  {$I-}
  Assign(T, Name);
  Reset(T);
  Err := IOResult;
  if Err = 0 then
  begin
    Close(T);
    Err := IOResult;
    FileExists := True;
  end
  else
    FileExists := False;
  {$I+}
end;

procedure DeleteIfExists(Name: String);
var
  T: Text;
  Err: Byte;
begin
  {$I-}
  Assign(T, Name);
  Erase(T);
  Err := IOResult;
  {$I+}
end;

function ReplaceExt(Name, NewExt: String): String;
var
  I, DotPos: Integer;
begin
  DotPos := 0;
  for I := Length(Name) downto 1 do
  begin
    if (Name[I] = '/') or (Name[I] = ':') then Break;
    if Name[I] = '.' then
    begin
      DotPos := I;
      Break;
    end;
  end;
  if DotPos > 0 then
    ReplaceExt := Copy(Name, 1, DotPos - 1) + NewExt
  else
    ReplaceExt := Name + NewExt;
end;

function ReadIdeFile(var Req: TIdeRequest): Boolean;
var
  T: Text;
  RowS, ColS: String[15];
  Err: Byte;
  Code: Integer;
begin
  {$I-}
  Assign(T, TmpFile);
  Reset(T);
  Err := IOResult;
  {$I+}
  if Err <> 0 then
  begin
    ReadIdeFile := False;
    Exit;
  end;

  {$I-}
  ReadLn(T, Req.Act);
  ReadLn(T, Req.Src);
  ReadLn(T, Req.OutBin);
  ReadLn(T, RowS);
  ReadLn(T, ColS);
  Close(T);
  Err := IOResult;
  {$I+}

  Val(RowS, Req.Row, Code);
  if Code <> 0 then Req.Row := 1;
  Val(ColS, Req.Col, Code);
  if Code <> 0 then Req.Col := 1;

  ReadIdeFile := (Err = 0) and (Req.Src <> '');
end;

function WriteIdeFile(var Req: TIdeRequest): Boolean;
var
  T: Text;
  Err: Byte;
begin
  DeleteIfExists(TmpFile);
  {$I-}
  Assign(T, TmpFile);
  Rewrite(T);
  Err := IOResult;
  if Err = 0 then
  begin
    WriteLn(T, Req.Act);
    WriteLn(T, Req.Src);
    WriteLn(T, Req.OutBin);
    WriteLn(T, Req.Row);
    WriteLn(T, Req.Col);
    Close(T);
    Err := IOResult;
  end;
  {$I+}
  WriteIdeFile := Err = 0;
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
