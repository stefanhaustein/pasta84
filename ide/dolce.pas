program Dolce;

{$A+,U-}

{$i sysutils.pas}
{$i sysexec.pas}
{$i handoff.inc}
{$i common.inc}
{$i exec.inc}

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
  DeleteFile(OutBin);
  if HasBinSidecar then
  begin
    Sidecar := ReplaceExt(SrcFile, '.BIN');
    DeleteFile(Sidecar);
  end;
  DeleteFile(ErrFile);
end;

function BuildSource: Boolean;
var
  Ir4File: String;
begin
  WriteLn('Building ', SrcFile, '...');
  if HasExt(SrcFile, '.pas') then
  begin
    Ir4File := ReplaceExt(SrcFile, '.i4g');
    DeleteFile(Ir4File);
    if RunPasta(SrcFile) then
      BuildSource := RunIr4c(Ir4File)
    else
      BuildSource := False;
  end
  else if HasExt(SrcFile, '.ir4') or HasExt(SrcFile, '.i4g') then
    BuildSource := RunIr4c(SrcFile)
  else
    BuildSource := False;
end;

procedure RunOutput;
begin
  WriteLn;
  if IdeReq.Args <> '' then
    WriteLn('Running ', OutBin, ' ', IdeReq.Args, '...')
  else
    WriteLn('Running ', OutBin, '...');
  RunBin(OutBin, '', IdeReq.Args);
end;

procedure WaitReturn(Prefix: TStr64; Force: Boolean);
begin
  if Prefix <> '' then Write(Prefix);
  if Force then
  begin
    Write('Press any key to return to pano...');
    ReadKey;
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
  InitTargetConfig;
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

    if (not ReadIdeFile(IdeReq)) or ((IdeReq.Act <> 'C') and (IdeReq.Act <> 'R')) then
      Break;
    SrcFile := IdeReq.Src;
    OutBin := ReplaceExt(SrcFile, ExeExt);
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

begin
  RunIdeLoop;
end.
