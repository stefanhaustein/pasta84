{ mcp_x16gs.inc - Commander X16GS resident Bank $F0 IDE & selftest runner }

{$l x16gs_p.ir4}

const
  TestDir = 'pasta84/tests/';
  HostRoute = '                          X16GS ---> X16GS';
  PanoTool = 'PANO.PRG';
  PastaTool = 'PASTA80.PRG';
  Ir4cTool = 'IR4C.PRG';
  Ir4cFlags = '--verbose -t x16gs -I pasta84/rtl -I lib -o ';
  IdeBanner = '';

var
  Dummy: Char;

procedure SetX16Args(var Prog, Params: String); external 'pas_x16gs_setargs';
procedure ClearX16Args; external 'pas_x16gs_clearargs';
function ExecX16Prg(var Path: String): Integer; external 'pas_x16gs_exec';

procedure RunBin(var Path: String; Fallback: TStr16; var Params: String);
var
  Rc: Integer;
  Fb: String;
begin
  if Length(Params) > 0 then
    SetX16Args(Path, Params)
  else
    ClearX16Args;
  Rc := ExecX16Prg(Path);
  if (Rc <> 0) and (Fallback <> '') then
  begin
    Fb := Fallback;
    if Length(Params) > 0 then
      SetX16Args(Fb, Params);
    Rc := ExecX16Prg(Fb);
  end;
  ClearX16Args;
  if Rc <> 0 then
    DosExitCode := 1
  else
    DosExitCode := 0;
end;

procedure RunTool(Name: TStr16; var Params: String);
var
  Path: String;
begin
  Path := Name;
  RunBin(Path, '', Params);
end;
