program Selftest;

{$A+,U-}

{$i sysutils.pas}
{$i sysexec.pas}
{$i ide/handoff.inc}
{$i ide/common.inc}
{$i ide/exec.inc}
{$i ide/chain.inc}

const
  NumSuites = 7;

type
  TSuiteName = String[10];
  TSuite = record
    Name: TSuiteName;
    Exp, Passed, Failed: Integer;
    PastaDSec, Ir4cDSec, RunDSec: Integer;
    Ran: Boolean;
  end;

var
  Suites: array[1..NumSuites] of TSuite;
  SuiteStartMs: Real;

procedure StartSuiteTimer;
begin
  SuiteStartMs := GetTickCount;
end;

function ReadSuiteDSec: Integer;
begin
  ReadSuiteDSec := Round((GetTickCount - SuiteStartMs) / 100.0);
end;

procedure WriteDSecCol(DSec: Integer);
begin
  if DSec < 0 then
    Write('      ???')
  else
    Write((DSec div 10):6, '.', (DSec mod 10), 's');
end;

procedure ResetSuite(var S: TSuite);
begin
  S.Ran := False;
  S.Passed := 0;
  S.Failed := 0;
  S.PastaDSec := -1;
  S.Ir4cDSec := -1;
  S.RunDSec := -1;
end;

procedure InitSuites;
var
  I: Integer;
begin
  { Keep expected assertion counts in sync with SUITES in pasta84/selftest.py }
  Suites[1].Name := 'core';     Suites[1].Exp := 1572;
  Suites[2].Name := 'heap';     Suites[2].Exp := 26;
  Suites[3].Name := 'files';    Suites[3].Exp := 194;
  Suites[4].Name := 'more';     Suites[4].Exp := 49;
  Suites[5].Name := 'params';   Suites[5].Exp := 6;
  Suites[6].Name := 'sound';    Suites[6].Exp := 4;
  Suites[7].Name := 'overlays'; Suites[7].Exp := 32;
  for I := 1 to NumSuites do
    ResetSuite(Suites[I]);
end;

procedure MakeUpperSidecar(var Stem: TSuiteName; var OutName: String);
var
  K: Integer;
  C: Char;
begin
  OutName := '';
  for K := 1 to Length(Stem) do
  begin
    C := Stem[K];
    if (C >= 'a') and (C <= 'z') then
      C := Chr(Ord(C) - 32);
    SetLength(OutName, K);
    OutName[K] := C;
  end;
  AppendLit(OutName, '.BIN');
end;

procedure RunOneSuite(Idx: Integer);
var
  Ir4File, Sidecar, Params: String;
  Ok: Boolean;
  F: Integer;
begin
  ResetSuite(Suites[Idx]);

  SrcFile := TestDir;
  AppendLit(SrcFile, Suites[Idx].Name);
  AppendLit(SrcFile, '.pas');
  if not FileExists(SrcFile) then
  begin
    SrcFile := '';
    AppendLit(SrcFile, Suites[Idx].Name);
    AppendLit(SrcFile, '.pas');
  end;
  if not FileExists(SrcFile) then
  begin
    WriteLn('Missing: ', SrcFile);
    Exit;
  end;

  Ir4File := ReplaceExt(SrcFile, '.i4g');
  OutBin := Suites[Idx].Name + ExeExt;
  MakeUpperSidecar(Suites[Idx].Name, Sidecar);
  DeleteFile(Ir4File);
  DeleteFile(OutBin);
  if HasBinSidecar then
    DeleteFile(Sidecar);

  StartSuiteTimer;
  WriteLn('Building ', Suites[Idx].Name, '...');
  Ok := RunPasta(SrcFile);
  Suites[Idx].PastaDSec := ReadSuiteDSec;
  if not Ok then
  begin
    WriteLn('Pascal compile failed: ', Suites[Idx].Name);
    Exit;
  end;

  StartSuiteTimer;
  Ok := RunIr4c(Ir4File);
  Suites[Idx].Ir4cDSec := ReadSuiteDSec;
  DeleteFile(Ir4File);
  if not Ok then
  begin
    WriteLn('IR4 compile failed: ', Suites[Idx].Name);
    Exit;
  end;

  Write(#12);
  if Suites[Idx].Name = 'params' then
    Params := 'TIC TAC     TOE'
  else
    SetLength(Params, 0);
  StartSuiteTimer;
  RunBin(OutBin, '', Params);
  Suites[Idx].RunDSec := ReadSuiteDSec;
  DeleteFile(OutBin);
  if HasBinSidecar then
    DeleteFile(Sidecar);

  if (DosExitCode >= 100) and (DosExitCode <= 250) then
  begin
    F := DosExitCode - 100;
    if F > Suites[Idx].Exp then
      F := Suites[Idx].Exp;
    Suites[Idx].Ran := True;
    Suites[Idx].Failed := F;
    Suites[Idx].Passed := Suites[Idx].Exp - F;
  end;
end;

function SumDSec(A, B, C: Integer): Integer;
var
  Total: Integer;
begin
  if (A < 0) and (B < 0) and (C < 0) then
  begin
    SumDSec := -1;
    Exit;
  end;
  Total := 0;
  if A >= 0 then Total := Total + A;
  if B >= 0 then Total := Total + B;
  if C >= 0 then Total := Total + C;
  SumDSec := Total;
end;

procedure WriteSuiteRow(var S: TSuite; RowTotal: Integer);
begin
  if S.Ran then
    Write(S.Name:8, (S.Passed + S.Failed):9, S.Passed:9, S.Failed:9)
  else
    Write(S.Name:8, '      ???      ???      ???');
  WriteDSecCol(S.PastaDSec);
  WriteDSecCol(S.Ir4cDSec);
  WriteDSecCol(S.RunDSec);
  WriteDSecCol(RowTotal);
  WriteLn;
end;

procedure ParseSelftestArgs(var SingleOnly, WaitKey, IsResume: Boolean; var Filter: String);
var
  I: Integer;
begin
  SingleOnly := False;
  WaitKey := False;
  IsResume := False;
  SetLength(Filter, 0);
  for I := 1 to ParamCount do
  begin
    if ParamStr(I) = '--wait' then
      WaitKey := True
    else if ParamStr(I) = '--resume' then
      IsResume := True
    else if ParamStr(I) <> '--selftest' then
    begin
      SingleOnly := True;
      Filter := ParamStr(I);
    end;
  end;
end;

function SelftestStateFile: String;
begin
  SelftestStateFile := RootDir + 'SELFTEST.DAT';
end;

function SelftestToolName: String;
begin
  if HasBinSidecar then
    SelftestToolName := 'SELFTEST' + ExeExt
  else
    SelftestToolName := ToolDir + 'selftest' + ExeExt;
end;

procedure SaveSelftestState(CurIdx: Integer; SingleOnly, WaitKey: Boolean;
                            var Filter, CurSrc, CurOut: String);
var
  T: Text;
  I: Integer;
begin
  Assign(T, SelftestStateFile);
  Rewrite(T);
  WriteLn(T, CurIdx);
  if SingleOnly then WriteLn(T, 1) else WriteLn(T, 0);
  if WaitKey then WriteLn(T, 1) else WriteLn(T, 0);
  WriteLn(T, Filter);
  WriteLn(T, CurSrc);
  WriteLn(T, CurOut);
  for I := 1 to NumSuites do
  begin
    if Suites[I].Ran then WriteLn(T, 1) else WriteLn(T, 0);
    WriteLn(T, Suites[I].Passed);
    WriteLn(T, Suites[I].Failed);
    WriteLn(T, Suites[I].PastaDSec);
    WriteLn(T, Suites[I].Ir4cDSec);
    WriteLn(T, Suites[I].RunDSec);
  end;
  Close(T);
end;

function LoadSelftestState(var CurIdx: Integer; var SingleOnly, WaitKey: Boolean;
                           var Filter, CurSrc, CurOut: String): Boolean;
var
  T: Text;
  I, V: Integer;
  Err: Byte;
begin
  {$I-}
  Assign(T, SelftestStateFile);
  Reset(T);
  Err := IOResult;
  {$I+}
  if Err <> 0 then
  begin
    LoadSelftestState := False;
    Exit;
  end;
  ReadLn(T, CurIdx);
  ReadLn(T, V); SingleOnly := V <> 0;
  ReadLn(T, V); WaitKey := V <> 0;
  ReadLn(T, Filter);
  ReadLn(T, CurSrc);
  ReadLn(T, CurOut);
  for I := 1 to NumSuites do
  begin
    ReadLn(T, V); Suites[I].Ran := V <> 0;
    ReadLn(T, Suites[I].Passed);
    ReadLn(T, Suites[I].Failed);
    ReadLn(T, Suites[I].PastaDSec);
    ReadLn(T, Suites[I].Ir4cDSec);
    ReadLn(T, Suites[I].RunDSec);
  end;
  Close(T);
  LoadSelftestState := True;
end;

function QueueSuiteChain(Idx: Integer; var CurSrc, CurOut: String): Boolean;
var
  Ir4File, Sidecar, Params: String;
begin
  ResetSuite(Suites[Idx]);
  CurSrc := TestDir;
  AppendLit(CurSrc, Suites[Idx].Name);
  AppendLit(CurSrc, '.pas');
  if not FileExists(CurSrc) then
  begin
    CurSrc := '';
    AppendLit(CurSrc, Suites[Idx].Name);
    AppendLit(CurSrc, '.pas');
  end;
  if not FileExists(CurSrc) then
  begin
    WriteLn('Missing: ', CurSrc);
    QueueSuiteChain := False;
    Exit;
  end;

  Ir4File := ReplaceExt(CurSrc, '.i4g');
  if HasSystemTarget(SystemTargetArm64) then
    CurOut := ReplaceExt(CurSrc, ExeExt)
  else
    CurOut := Suites[Idx].Name + ExeExt;
  MakeUpperSidecar(Suites[Idx].Name, Sidecar);
  DeleteFile(Ir4File);
  DeleteFile(CurOut);
  if HasBinSidecar then DeleteFile(Sidecar);

  WriteLn('Building ', Suites[Idx].Name, '...');
  ChainBegin;
  ChainPastaParams(CurSrc, Params);
  ChainStep('R', ToolDir + PastaTool, Params);
  ChainIr4cParams(Ir4File, CurOut, Params);
  ChainStep('R', ToolDir + Ir4cTool, Params);
  if Suites[Idx].Name = 'params' then
    Params := 'TIC TAC     TOE'
  else
    SetLength(Params, 0);
  ChainStep('R', CurOut, Params);
  ChainStep('A', SelftestToolName, '--resume');
  ChainCommit;
  QueueSuiteChain := True;
end;

procedure RunSuites(SingleOnly: Boolean; var Filter: String);
var
  I: Integer;
begin
  for I := 1 to NumSuites do
  begin
    if (not SingleOnly) or (Suites[I].Name = Filter) then
      RunOneSuite(I);
  end;
end;

procedure PrintReport(SingleOnly: Boolean; var Filter: String);
var
  I, TotalP, TotalF, TotalExp, TotalPasta, TotalIr4c, TotalRun, RowTotal: Integer;
  AllOk, MissingAny: Boolean;
begin
  WriteLn;
  Write(#12);
  WriteLn('======================================');
  WriteLn('Results of PASTA/80 version 1.00 tests');
  WriteLn('======================================');
  WriteLn;
  for I := 1 to (71 - Length(HostRoute)) div 2 do
    Write(' ');
  WriteLn(HostRoute);
  WriteLn;
  WriteLn('   Tests    Cases   Passed   Failed PASTA/80     ir4c      Run    Total');
  WriteLn('-------- -------- -------- -------- -------- -------- -------- --------');

  TotalP := 0;
  TotalF := 0;
  TotalExp := 0;
  TotalPasta := 0;
  TotalIr4c := 0;
  TotalRun := 0;
  MissingAny := False;

  for I := 1 to NumSuites do
  begin
    if (not SingleOnly) or (Suites[I].Name = Filter) then
    begin
      TotalExp := TotalExp + Suites[I].Exp;
      if Suites[I].PastaDSec >= 0 then
        TotalPasta := TotalPasta + Suites[I].PastaDSec;
      if Suites[I].Ir4cDSec >= 0 then
        TotalIr4c := TotalIr4c + Suites[I].Ir4cDSec;
      if Suites[I].RunDSec >= 0 then
        TotalRun := TotalRun + Suites[I].RunDSec;
      RowTotal := SumDSec(Suites[I].PastaDSec, Suites[I].Ir4cDSec, Suites[I].RunDSec);
      WriteSuiteRow(Suites[I], RowTotal);
      if Suites[I].Ran then
      begin
        TotalP := TotalP + Suites[I].Passed;
        TotalF := TotalF + Suites[I].Failed;
      end
      else
        MissingAny := True;
    end;
  end;

  WriteLn('-------- -------- -------- -------- -------- -------- -------- --------');
  Write('Total':8, (TotalP + TotalF):9, TotalP:9, TotalF:9);
  WriteDSecCol(TotalPasta);
  WriteDSecCol(TotalIr4c);
  WriteDSecCol(TotalRun);
  WriteDSecCol(TotalPasta + TotalIr4c + TotalRun);
  WriteLn;
  WriteLn;

  if (not MissingAny) and ((TotalP + TotalF) <> TotalExp) then
  begin
    WriteLn('Wrong number of tests (', TotalExp, ' expected)!');
    WriteLn;
  end;

  AllOk := (not MissingAny) and (TotalF = 0) and ((TotalP + TotalF) = TotalExp);
  if AllOk then
    WriteLn('                             [  PASS  ]')
  else
    WriteLn('                             [  FAIL  ]');
  WriteLn;
end;

procedure RunSelfTest;
var
  SingleOnly, WaitKey, IsResume: Boolean;
  Filter, CurSrc, CurOut, Sidecar: String;
  CurIdx, F, Rc: Integer;
  CRes: TChainResult;
begin
  InitTargetConfig;
  InitSuites;
  ParseSelftestArgs(SingleOnly, WaitKey, IsResume, Filter);

  if IsResume then
  begin
    if not LoadSelftestState(CurIdx, SingleOnly, WaitKey, Filter, CurSrc, CurOut) then
    begin
      WriteLn('Missing ', SelftestStateFile);
      Exit;
    end;
    if (CurIdx >= 1) and (CurIdx <= NumSuites) and ChainReadResults(CRes) then
    begin
      if CRes.Count >= 1 then Suites[CurIdx].PastaDSec := CRes.DSec[1];
      if CRes.Count >= 2 then Suites[CurIdx].Ir4cDSec := CRes.DSec[2];
      if CRes.Count >= 3 then
      begin
        if CRes.DSec[3] >= 0 then Suites[CurIdx].RunDSec := CRes.DSec[3];
        Rc := CRes.ExitCode[3];
        if (Rc >= 100) and (Rc <= 250) then
        begin
          F := Rc - 100;
          if F > Suites[CurIdx].Exp then F := Suites[CurIdx].Exp;
          Suites[CurIdx].Ran := True;
          Suites[CurIdx].Failed := F;
          Suites[CurIdx].Passed := Suites[CurIdx].Exp - F;
        end;
      end;
      DeleteFile(ReplaceExt(CurSrc, '.i4g'));
      DeleteFile(CurOut);
      if HasBinSidecar then
      begin
        MakeUpperSidecar(Suites[CurIdx].Name, Sidecar);
        DeleteFile(Sidecar);
      end;
    end;
    CurIdx := CurIdx + 1;
  end
  else
  begin
    if WaitKey then
    begin
      WriteLn('Press any key to start selftest...');
      ReadKey;
    end;
    CurIdx := 1;
  end;

  while (CurIdx <= NumSuites) and SingleOnly and (Suites[CurIdx].Name <> Filter) do
    CurIdx := CurIdx + 1;

  while CurIdx <= NumSuites do
  begin
    if QueueSuiteChain(CurIdx, CurSrc, CurOut) then
    begin
      SaveSelftestState(CurIdx, SingleOnly, WaitKey, Filter, CurSrc, CurOut);
      Exit;
    end;
    CurIdx := CurIdx + 1;
    while (CurIdx <= NumSuites) and SingleOnly and (Suites[CurIdx].Name <> Filter) do
      CurIdx := CurIdx + 1;
  end;

  DeleteFile(SelftestStateFile);
  PrintReport(SingleOnly, Filter);
  if WaitKey then
  begin
    WriteLn('Press any key to exit...');
    ReadKey;
  end;
end;

begin
  RunSelfTest;
end.
