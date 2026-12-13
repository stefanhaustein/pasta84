{ common.inc - Shared target config and string helpers for dolce and selftest }

type
  TStr64 = String[64];
  TStr16 = String[16];

var
  SrcFile, OutBin: String;
  IdeReq: TIdeRequest;
  TestDir, HostRoute, Ir4cFlags, ToolDir, RootDir, IdeBanner: String;
  PanoTool, PastaTool, Ir4cTool: TStr16;
  HasBinSidecar: Boolean;

procedure InitTargetConfig;
var
  TargetName, TargetArg: TStr64;
begin
  HasBinSidecar := HasSystemTarget(SystemTargetX16GS);
  if HasSystemTarget(SystemTargetAgon) then
  begin
    TargetName := 'Agon';
    TargetArg := 'agon';
    RootDir := '/';
    ToolDir := '/bin/';
    IdeBanner := 'I wish I could get eZ80 support in Spectrum Next for Christmas...';
  end
  else if HasSystemTarget(SystemTargetAmiga) then
  begin
    TargetName := 'Amiga';
    TargetArg := 'amiga';
    RootDir := '';
    ToolDir := 'C:';
    IdeBanner := 'Welcome to PASTA/80 on AmigaOS!';
  end
  else if HasSystemTarget(SystemTargetArm64) then
  begin
    TargetName := 'ARM64';
    TargetArg := 'arm64';
    RootDir := '';
    ToolDir := '';
    IdeBanner := 'Welcome to PASTA/80 on ARM64!';
  end
  else if HasSystemTarget(SystemTargetWeb) then
  begin
    TargetName := 'Web';
    TargetArg := 'bc32 --platform web';
    RootDir := '/';
    ToolDir := '/bin/';
    IdeBanner := 'Welcome to PASTA/80 on the Web!';
  end
  else if HasSystemTarget(SystemTargetX16GS) then
  begin
    TargetName := 'X16GS';
    TargetArg := 'x16gs';
    RootDir := '';
    ToolDir := '';
    IdeBanner := '';
  end;

  TestDir := RootDir + 'pasta84/tests/';
  HostRoute := TargetName + ' ---> ' + TargetName;
  if HasSystemTarget(SystemTargetArm64) then
    Ir4cFlags := '--verbose -t arm64 -I pasta84/rtl -o '
  else
    Ir4cFlags := '--verbose -t ' + TargetArg + ' -I ' + RootDir + 'pasta84/rtl -I ' + RootDir + 'lib -o ';
  if HasBinSidecar then
  begin
    PanoTool := 'PANO' + ExeExt;
    PastaTool := 'PASTA80' + ExeExt;
    Ir4cTool := 'IR4C' + ExeExt;
  end
  else
  begin
    PanoTool := 'pano' + ExeExt;
    PastaTool := 'pasta80' + ExeExt;
    Ir4cTool := 'ir4c' + ExeExt;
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
