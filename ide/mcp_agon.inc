{ mcp_agon.inc - Agon MOSlet resident IDE runner for mcp }

{$l agon_p.ir4}

const
  TestDir = '/pasta84/tests/';
  HostRoute = '                           Agon ---> Agon';
  PanoTool = 'pano.bin';
  PastaTool = 'pasta80.bin';
  Ir4cTool = 'ir4c.bin';
  Ir4cFlags = '--verbose -t agon -I /pasta84/rtl -I /lib -o ';
  IdeBanner = 'I wish I could get eZ80 support in Spectrum Next for Christmas...';

var
  Dummy: Char;

function McpOscli(CmdAddr: Integer): Byte; external 'pas_mos_oscli';

procedure McpExec(Command: TStr16; var Params: String);
var
  CmdBuf: String;
  L: Integer;
begin
  CmdBuf := Command;
  if Length(Params) > 0 then
  begin
    AppendLit(CmdBuf, ' ');
    AppendVar(CmdBuf, Params);
  end;
  L := Length(CmdBuf);
  if L = 255 then L := 254;
  CmdBuf[L + 1] := #0;
  DosExitCode := McpOscli(Addr(CmdBuf) + 1);
end;

procedure RunBin(var Path: String; Fallback: TStr16; var Params: String);
var
  Arg: String;
begin
  Arg := Path;
  AppendLit(Arg, ' 0x40000');
  McpExec('load', Arg);
  if (DosExitCode <> 0) and (Fallback <> '') then
  begin
    Arg := Fallback;
    AppendLit(Arg, ' 0x40000');
    McpExec('load', Arg);
  end;
  if DosExitCode <> 0 then Exit;

  Arg := '0x40000';
  if Length(Params) > 0 then
  begin
    AppendLit(Arg, ' ');
    AppendVar(Arg, Params);
  end;
  McpExec('run', Arg);
end;

procedure RunTool(Name: TStr16; var Params: String);
var
  Path: String;
begin
  Path := '/bin/';
  AppendLit(Path, Name);
  RunBin(Path, Name, Params);
end;
