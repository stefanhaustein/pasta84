{ runner_common.inc - Shared string/request helpers for mcp and selftest }

{$i sysutils.pas}
{$i ide_proto.inc}

type
  TStr64 = String[64];
  TStr16 = String[15];

var
  SrcFile, OutBin: String;
  IdeReq: TIdeRequest;

procedure AppendSub(var Dst, Src: String; Start, Count: Integer);
var
  DL, SL, Avail: Integer;
begin
  SL := Length(Src);
  if (Start < 1) or (Start > SL) or (Count <= 0) then Exit;
  Avail := SL - Start + 1;
  if Count > Avail then Count := Avail;
  DL := Length(Dst);
  if DL + Count > 255 then Count := 255 - DL;
  if Count <= 0 then Exit;
  Move(Src[Start], Dst[DL + 1], Count);
  SetLength(Dst, DL + Count);
end;

procedure AppendVar(var Dst, Src: String);
begin
  AppendSub(Dst, Src, 1, Length(Src));
end;

procedure AppendLit(var Dst: String; Lit: TStr64);
var
  DL, LL: Integer;
begin
  LL := Length(Lit);
  if LL <= 0 then Exit;
  DL := Length(Dst);
  if DL + LL > 255 then LL := 255 - DL;
  if LL <= 0 then Exit;
  Move(Lit[1], Dst[DL + 1], LL);
  SetLength(Dst, DL + LL);
end;

function HasExt(var Name: String; Ext: TStr16): Boolean;
var
  I, LName, LExt: Integer;
  C1, C2: Char;
begin
  LName := Length(Name);
  LExt := Length(Ext);
  if LName < LExt then
  begin
    HasExt := False;
    Exit;
  end;
  for I := 1 to LExt do
  begin
    C1 := Name[LName - LExt + I];
    C2 := Ext[I];
    if (C1 >= 'A') and (C1 <= 'Z') then C1 := Chr(Ord(C1) + 32);
    if (C2 >= 'A') and (C2 <= 'Z') then C2 := Chr(Ord(C2) + 32);
    if C1 <> C2 then
    begin
      HasExt := False;
      Exit;
    end;
  end;
  HasExt := True;
end;
