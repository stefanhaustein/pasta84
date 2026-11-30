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
    BinExt          = '.bin';
    HasUpperSidecar = False;
  {$endif}
{$endif}

type
  TIdeRequest = record
    Act: String[15];
    Src: String[64];
    OutBin: String[64];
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
