(* PASTA/80 Dos unit declarations *)
{$l dos_p.ir4}

const
  ReadOnly  = $01;
  Hidden    = $02;
  SysFile   = $04;
  VolumeID  = $08;
  Directory = $10;
  Archive   = $20;
  AnyFile   = $3F;

type
  SearchRec = record
    Handle: Integer;
    ReqAttr: Integer;
    Attr: Byte;
    Size: Integer;
    Pattern: String[32];
    Name: String;
  end;

var
  DosError: Integer;

function GetEnv(Name: String): String; external 'pas_getenv';
function FExpand(Path: String): String; external 'pas_fexpand';
procedure GetDir(Drive: Byte; var S: String); external 'pas_getdir';

function __DosFindOpen(var Dir: String): Integer; external 'pas_findopen';
function __DosFindRead(Handle: Integer; var Name: String; var Attr: Byte; var Size: Integer): Integer; external 'pas_findread';
procedure __DosFindClose(Handle: Integer); external 'pas_findclose';

function __DosMatch(var Pat: String; var Name: String): Boolean;
var
  I, PL, NL, StarPos: Integer;
begin
  PL := Length(Pat);
  NL := Length(Name);
  if (PL = 0) or (Pat = '*') or (Pat = '*.*') then
  begin
    __DosMatch := True;
    Exit;
  end;
  StarPos := 0;
  for I := 1 to PL do
    if Pat[I] = '*' then
    begin
      StarPos := I;
      Break;
    end;
  if StarPos = 0 then
  begin
    if PL <> NL then
    begin
      __DosMatch := False;
      Exit;
    end;
    for I := 1 to PL do
      if UpCase(Pat[I]) <> UpCase(Name[I]) then
      begin
        __DosMatch := False;
        Exit;
      end;
    __DosMatch := True;
    Exit;
  end;
  if NL < PL - 1 then
  begin
    __DosMatch := False;
    Exit;
  end;
  for I := 1 to StarPos - 1 do
    if UpCase(Pat[I]) <> UpCase(Name[I]) then
    begin
      __DosMatch := False;
      Exit;
    end;
  for I := 1 to PL - StarPos do
    if UpCase(Pat[PL - I + 1]) <> UpCase(Name[NL - I + 1]) then
    begin
      __DosMatch := False;
      Exit;
    end;
  __DosMatch := True;
end;

procedure FindNext(var F: SearchRec);
var
  NLen: Integer;
begin
  if F.Handle < 0 then
  begin
    DosError := 18;
    Exit;
  end;
  while True do
  begin
    NLen := __DosFindRead(F.Handle, F.Name, F.Attr, F.Size);
    if NLen <= 0 then
    begin
      DosError := 18;
      Exit;
    end;
    if ((F.Attr and Directory) <> 0) and ((F.ReqAttr and Directory) = 0) then
      Continue;
    if __DosMatch(F.Pattern, F.Name) then
    begin
      DosError := 0;
      Exit;
    end;
  end;
end;

procedure FindFirst(Path: String; Attr: Integer; var F: SearchRec);
var
  I, Sep: Integer;
  Dir: String;
begin
  Sep := 0;
  for I := Length(Path) downto 1 do
    if (Path[I] = '/') or (Path[I] = ':') then
    begin
      Sep := I;
      Break;
    end;
  if Sep = 0 then
  begin
    Dir := '';
    F.Pattern := Copy(Path, 1, 32);
  end
  else
  begin
    if Path[Sep] = ':' then
      Dir := Copy(Path, 1, Sep)
    else if Sep = 1 then
      Dir := '/'
    else
      Dir := Copy(Path, 1, Sep - 1);
    F.Pattern := Copy(Path, Sep + 1, 32);
  end;
  F.ReqAttr := Attr;
  F.Handle := __DosFindOpen(Dir);
  if F.Handle < 0 then
  begin
    DosError := 18;
    Exit;
  end;
  FindNext(F);
end;

procedure FindClose(var F: SearchRec);
begin
  if F.Handle >= 0 then
  begin
    __DosFindClose(F.Handle);
    F.Handle := -1;
  end;
end;
