{ mcp_amiga.inc - AmigaOS CLI IDE runner for mcp }

{$l amiga_p.ir4}

const
  TestDir = 'DH0:tests/';
  HostRoute = '                           Amiga ---> Amiga';
  PanoTool = 'pano';
  PastaTool = 'pasta80';
  Ir4cTool = 'ir4c';
  Ir4cFlags = '--verbose -t amiga -I DH0:rtl -I DH0:lib -o ';
  IdeBanner = 'Welcome to PASTA/80 on AmigaOS!';

var
  Dummy: Char;

function AmiSystem(CmdAddr: Integer): Integer; external 'pas_ami_system';

function ExecOne(var BinPath, Params: String): Integer;
var
  CmdBuf: String;
  L: Integer;
begin
  CmdBuf := BinPath;
  if Length(Params) > 0 then
  begin
    AppendLit(CmdBuf, ' ');
    AppendVar(CmdBuf, Params);
  end;
  L := Length(CmdBuf);
  if L = 255 then L := 254;
  CmdBuf[L + 1] := #0;
  ExecOne := AmiSystem(Addr(CmdBuf) + 1);
end;

procedure RunBin(var Path: String; Fallback: TStr16; var Params: String);
var
  FbStr: String;
  Rc: Integer;
begin
  Rc := ExecOne(Path, Params);
  if (Rc < 0) and (Fallback <> '') then
  begin
    FbStr := Fallback;
    Rc := ExecOne(FbStr, Params);
  end;
  if Rc = 0 then
    DosExitCode := 0
  else if (Rc > 0) and (Rc <= 255) then
    DosExitCode := Rc
  else
    DosExitCode := 1;
end;

procedure RunTool(Name: TStr16; var Params: String);
var
  Path: String;
begin
  Path := 'C:';
  AppendLit(Path, Name);
  RunBin(Path, Name, Params);
end;
