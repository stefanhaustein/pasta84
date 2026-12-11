{ runner_common.inc - Shared string/request helpers for mcp and selftest }

{$i sysutils.pas}
{$i ide_proto.inc}

type
  TStr64 = String[64];
  TStr16 = String[15];

var
  SrcFile, OutBin: String;
  IdeReq: TIdeRequest;
  TestDir, HostRoute, Ir4cFlags, ToolPrefix, IdeBanner: String;
  PanoTool, PastaTool, Ir4cTool: TStr16;
  HasUpperSidecar: Boolean;

procedure InitTargetConfig;
begin
  HasUpperSidecar := HasSystemTarget(stX16GS);
  if HasSystemTarget(stAgon) then
  begin
    TestDir := '/pasta84/tests/';
    HostRoute := '                           Agon ---> Agon';
    PanoTool := 'pano.bin';
    PastaTool := 'pasta80.bin';
    Ir4cTool := 'ir4c.bin';
    Ir4cFlags := '--verbose -t agon -I /pasta84/rtl -I /lib -o ';
    ToolPrefix := '/mos/';
    IdeBanner := 'I wish I could get eZ80 support in Spectrum Next for Christmas...';
  end
  else if HasSystemTarget(stAmiga) then
  begin
    TestDir := 'DH0:tests/';
    HostRoute := '                           Amiga ---> Amiga';
    PanoTool := 'pano';
    PastaTool := 'pasta80';
    Ir4cTool := 'ir4c';
    Ir4cFlags := '--verbose -t amiga -I DH0:rtl -I DH0:lib -o ';
    ToolPrefix := 'C:';
    IdeBanner := 'Welcome to PASTA/80 on AmigaOS!';
  end
  else if HasSystemTarget(stArm64) then
  begin
    TestDir := 'pasta84/tests/';
    HostRoute := '                          ARM64 ---> ARM64';
    PanoTool := 'pano';
    PastaTool := 'pasta80';
    Ir4cTool := 'ir4c';
    Ir4cFlags := '--verbose -t arm64 -I pasta84/rtl -I lib -o ';
    ToolPrefix := '';
    IdeBanner := 'Welcome to PASTA/80 on ARM64!';
  end
  else if HasSystemTarget(stWeb) then
  begin
    TestDir := '/pasta84/tests/';
    HostRoute := '                            Web ---> Web';
    PanoTool := 'pano.bc';
    PastaTool := 'pasta80.bc';
    Ir4cTool := 'ir4c.bc';
    Ir4cFlags := '--verbose -t bc32 --platform web -I /pasta84/rtl -I /lib -o ';
    ToolPrefix := '/bin/';
    IdeBanner := 'Welcome to PASTA/80 on the Web!';
  end
  else if HasSystemTarget(stX16GS) then
  begin
    TestDir := 'pasta84/tests/';
    HostRoute := '                          X16GS ---> X16GS';
    PanoTool := 'PANO.PRG';
    PastaTool := 'PASTA80.PRG';
    Ir4cTool := 'IR4C.PRG';
    Ir4cFlags := '--verbose -t x16gs -I pasta84/rtl -I lib -o ';
    ToolPrefix := '';
    IdeBanner := '';
  end;
end;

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
