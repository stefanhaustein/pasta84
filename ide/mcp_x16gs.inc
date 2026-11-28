{ mcp_x16gs.inc - Commander X16GS resident Bank $F0 IDE & selftest runner }

{$l x16gs_p.ir4}
{$i err_asm.inc}

const
  BinExt = '.PRG';
  TestDir = 'pasta84/tests/';
  HostRoute = '                          X16GS ---> X16GS';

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

procedure ReplaceExt(var Name: String; NewExt: TStr16; var OutName: String);
var
  I: Integer;
begin
  I := Length(Name);
  while (I > 0) and (Name[I] <> '.') and (Name[I] <> '/') do
    Dec(I);
  OutName := Name;
  if (I > 0) and (Name[I] = '.') then
    SetLength(OutName, I - 1);
  AppendLit(OutName, NewExt);
end;

procedure RunTool(Name: TStr16; var Params: String);
var
  Path: String;
begin
  Path := Name;
  RunBin(Path, '', Params);
end;

function RunPasta(var InFile: String): Boolean;
var
  Ir4File: String;
begin
  ReplaceExt(InFile, '.ir4', Ir4File);
  RunTool('PASTA80.PRG', InFile);
  RunPasta := (DosExitCode = 0) and FileExists(Ir4File);
end;

function RunIr4c(var InFile: String): Boolean;
var
  Params: String;
begin
  WriteLn('Compiling ', InFile, ' -> ', OutBin, '...');
  Params := '-t x16gs -I pasta84/rtl -I lib -o ';
  AppendVar(Params, OutBin);
  AppendLit(Params, ' ');
  AppendVar(Params, InFile);
  RunTool('IR4C.PRG', Params);
  RunIr4c := (DosExitCode = 0) and FileExists(OutBin);
end;

procedure RunIdeLoop;
begin
  WriteLn('X16GS IDE loop not yet wired.');
end;
