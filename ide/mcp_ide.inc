{ mcp_ide.inc - Shared compiler invocation and IDE loop for Agon, Amiga, and X16GS }

var
  Dummy: Char;

procedure RunBin(var Path: String; Fallback: TStr16; var Params: String);
var
  FbStr: String;
  Rc: Integer;
begin
  Rc := SysExec(Path, Params);
  if (Rc < 0) and (Fallback <> '') then
  begin
    FbStr := Fallback;
    Rc := SysExec(FbStr, Params);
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

procedure ParseIdeArgs(var WaitAfterCompile: Boolean);
var
  I: Integer;
  Arg: String;
begin
  SetLength(SrcFile, 0);
  WaitAfterCompile := False;
  for I := 1 to ParamCount do
  begin
    Arg := ParamStr(I);
    if Arg = '--wait' then
      WaitAfterCompile := True
    else if SrcFile = '' then
      SrcFile := Arg;
  end;
end;

procedure CleanOutputs;
var
  Sidecar: String;
begin
  DeleteIfExists(OutBin);
  if HasUpperSidecar then
  begin
    Sidecar := ReplaceExt(SrcFile, '.BIN');
    DeleteIfExists(Sidecar);
  end;
  DeleteIfExists(ErrFile);
end;

function BuildSource: Boolean;
var
  Ir4File: String;
begin
  WriteLn('Building ', SrcFile, '...');
  if HasExt(SrcFile, '.pas') then
  begin
    Ir4File := ReplaceExt(SrcFile, '.ir4');
    DeleteIfExists(Ir4File);
    if RunPasta(SrcFile) then
      BuildSource := RunIr4c(Ir4File)
    else
      BuildSource := False;
  end
  else if HasExt(SrcFile, '.ir4') then
    BuildSource := RunIr4c(SrcFile)
  else
    BuildSource := False;
end;

procedure RunOutput;
var
  EmptyParams: String;
begin
  WriteLn;
  WriteLn('Running ', OutBin, '...');
  SetLength(EmptyParams, 0);
  RunBin(OutBin, '', EmptyParams);
end;

procedure WaitReturn(Prefix: TStr64; Force: Boolean);
begin
  if Prefix <> '' then Write(Prefix);
  if Force then
  begin
    Write('Press any key to return to pano...');
    Dummy := ReadKey;
    WriteLn(' Returning to pano...');
  end
  else
    WriteLn('Returning to pano...');
end;

procedure RunIdeLoop;
var
  WaitAfterCompile, RunAfter: Boolean;
  PanoArgs: String;
begin
  ParseIdeArgs(WaitAfterCompile);
  WriteLn('Loading pano...');

  while True do
  begin
    PanoArgs := '--ide';
    if SrcFile <> '' then
    begin
      AppendLit(PanoArgs, ' ');
      AppendVar(PanoArgs, SrcFile);
    end;
    RunTool(PanoTool, PanoArgs);
    if DosExitCode <> 0 then
    begin
      WriteLn('Error launching ', PanoTool, ' (code ', DosExitCode, ')');
      Break;
    end;

    if not ReadIdeFile(IdeReq) then
      Break;
    SrcFile := IdeReq.Src;
    OutBin := IdeReq.OutBin;
    RunAfter := IdeReq.Act = 'R';

    Write(#12);
    if IdeBanner <> '' then
    begin
      WriteLn(IdeBanner);
      WriteLn;
    end;

    CleanOutputs;
    if BuildSource then
    begin
      IdeReq.Act := 'OK';
      WriteIdeFile(IdeReq);
      if RunAfter then
      begin
        RunOutput;
        WriteLn;
        WaitReturn('', True);
      end
      else
      begin
        if WaitAfterCompile then WriteLn;
        WaitReturn('', WaitAfterCompile);
      end;
    end
    else
    begin
      IdeReq.Act := 'ERR';
      WriteIdeFile(IdeReq);
      WriteLn;
      WaitReturn('Build failed. ', WaitAfterCompile);
    end;
  end;
end;
