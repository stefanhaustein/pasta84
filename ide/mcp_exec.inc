{ mcp_exec.inc - Shared child process and compiler invocation helpers }

procedure RunBin(var Path: String; Fallback: TStr16; var Params: String);
var
  FbStr: String;
  Rc: Integer;
{$ifdef SYS_ARM64}
  CmdPath, FullParams, Ir4Path: String;
begin
  if Path = 'pano' then
  begin
    CmdPath := './build/ir4c';
    FullParams := '--run --quiet -o build/pano_arm64.bin';
    AppendLit(FullParams, ' -I pasta84/rtl -I lib ');
    AppendLit(FullParams, 'pasta84/ide/pano.ir4 -- ');
    AppendVar(FullParams, Params);
    Rc := SysExec(CmdPath, FullParams);
  end
  else if Path = 'pasta80' then
  begin
    CmdPath := './pasta84/pasta80';
    Rc := SysExec(CmdPath, Params);
  end
  else if Path = 'ir4c' then
  begin
    CmdPath := './build/ir4c';
    Rc := SysExec(CmdPath, Params);
  end
  else if HasExt(Path, '.bin') then
  begin
    CmdPath := './build/ir4c';
    Ir4Path := ReplaceExt(Path, '.ir4');
    FullParams := '--run --quiet -o ';
    AppendVar(FullParams, Path);
    AppendLit(FullParams, ' -I pasta84/rtl -I lib ');
    AppendVar(FullParams, Ir4Path);
    if Params <> '' then
    begin
      AppendLit(FullParams, ' -- ');
      AppendVar(FullParams, Params);
    end;
    Rc := SysExec(CmdPath, FullParams);
  end
  else
    Rc := SysExec(Path, Params);
{$else}
begin
  Rc := SysExec(Path, Params);
  if (Rc < 0) and (Fallback <> '') then
  begin
    FbStr := Fallback;
    Rc := SysExec(FbStr, Params);
  end;
{$endif}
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
  Path := ToolPrefix;
  AppendLit(Path, Name);
  RunBin(Path, '', Params);
end;

procedure ErrfileParams(var P: String);
begin
  P := '--errfile ';
  AppendLit(P, ErrFile);
  AppendLit(P, ' ');
end;

function RunPasta(var InFile: String): Boolean;
var
  Ir4File, Params: String;
begin
  Ir4File := ReplaceExt(InFile, '.ir4');
  ErrfileParams(Params);
  AppendVar(Params, InFile);
  RunTool(PastaTool, Params);
  RunPasta := (DosExitCode = 0) and FileExists(Ir4File);
end;

function RunIr4c(var InFile: String): Boolean;
var
  Params: String;
begin
  WriteLn('Compiling ', InFile, ' -> ', OutBin, '...');
  ErrfileParams(Params);
  AppendLit(Params, Ir4cFlags);
  AppendVar(Params, OutBin);
  AppendLit(Params, ' ');
  AppendVar(Params, InFile);
  RunTool(Ir4cTool, Params);
  RunIr4c := (DosExitCode = 0) and FileExists(OutBin);
end;
