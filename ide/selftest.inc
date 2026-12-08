{ selftest.inc - On-device PASTA/80 selftest runner for mcp }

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
{$ifndef SYS_IR4}
  SuiteStartFrames: Real;
{$endif}

procedure StartSuiteTimer;
begin
{$ifdef SYS_IR4}
  ResetTimer;
{$else}
  SuiteStartFrames := Frames;
{$endif}
end;

function ReadSuiteDSec: Integer;
begin
{$ifdef SYS_IR4}
  ReadSuiteDSec := ElapsedDSec;
{$else}
  ReadSuiteDSec := Round((Frames - SuiteStartFrames) / 6.0);
{$endif}
end;

procedure WriteDSecCol(DSec: Integer);
begin
  if DSec < 0 then
    Write('       ???')
  else
    Write((DSec div 10):7, '.', (DSec mod 10), 's');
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

function ParseTailInt(var S: String; StartIdx: Integer; var Val: Integer): Boolean;
var
  I, L, N: Integer;
  Found: Boolean;
begin
  L := Length(S);
  I := StartIdx;
  while (I <= L) and ((S[I] < '0') or (S[I] > '9')) do
    Inc(I);
  N := 0;
  Found := False;
  while (I <= L) and (S[I] >= '0') and (S[I] <= '9') do
  begin
    N := N * 10 + (Ord(S[I]) - 48);
    Found := True;
    Inc(I);
  end;
  Val := N;
  ParseTailInt := Found;
end;

procedure PrepareResultFile;
var
  ResFile: Text;
begin
  {$i-}
  Assign(ResFile, 'SELFTEST.RES');
  Rewrite(ResFile);
  if IOResult = 0 then
    Close(ResFile);
  if IOResult <> 0 then ;
  {$i+}
end;

procedure ReadResultFile(var Passed, Failed: Integer; var Ok: Boolean);
var
  ResFile: Text;
  Line1, Line2: String;
  GotP, GotF: Boolean;
begin
  Ok := False;
  Passed := 0;
  Failed := 0;
  {$i-}
  Assign(ResFile, 'SELFTEST.RES');
  Reset(ResFile);
  if IOResult <> 0 then
  begin
    {$i+}
    Exit;
  end;
  Line1 := '';
  Line2 := '';
  if not Eof(ResFile) then ReadLn(ResFile, Line1);
  if not Eof(ResFile) then ReadLn(ResFile, Line2);
  Close(ResFile);
  Erase(ResFile);
  if IOResult <> 0 then ;
  {$i+}
  GotP := ParseTailInt(Line1, 1, Passed);
  GotF := ParseTailInt(Line2, 1, Failed);
  Ok := GotP and GotF and ((Passed + Failed) > 0);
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
  P, F: Integer;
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

  Ir4File := ReplaceExt(SrcFile, '.ir4');
  OutBin := '';
  AppendLit(OutBin, Suites[Idx].Name);
  AppendLit(OutBin, BinExt);
  MakeUpperSidecar(Suites[Idx].Name, Sidecar);
  DeleteIfExists(Ir4File);
  DeleteIfExists(OutBin);
  if HasUpperSidecar then
    DeleteIfExists(Sidecar);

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
  DeleteIfExists(Ir4File);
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
  PrepareResultFile;
  StartSuiteTimer;
  RunBin(OutBin, '', Params);
  Suites[Idx].RunDSec := ReadSuiteDSec;
  DeleteIfExists(OutBin);
  if HasUpperSidecar then
    DeleteIfExists(Sidecar);

  ReadResultFile(P, F, Ok);
  if Ok then
  begin
    Suites[Idx].Ran := True;
    Suites[Idx].Passed := P;
    Suites[Idx].Failed := F;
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
    Write(S.Name:8, (S.Passed + S.Failed):10, S.Passed:10, S.Failed:10)
  else
    Write(S.Name:8, '       ???       ???       ???');
  WriteDSecCol(S.PastaDSec);
  WriteDSecCol(S.Ir4cDSec);
  WriteDSecCol(S.RunDSec);
  WriteDSecCol(RowTotal);
  WriteLn;
end;

procedure ParseSelftestArgs(var SingleOnly, WaitKey: Boolean; var Filter: String);
var
  I: Integer;
begin
  SingleOnly := False;
  WaitKey := False;
  SetLength(Filter, 0);
  for I := 1 to ParamCount do
  begin
    if ParamStr(I) = '--wait' then
      WaitKey := True
    else if ParamStr(I) <> '--selftest' then
    begin
      SingleOnly := True;
      Filter := ParamStr(I);
    end;
  end;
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
  WriteLn(HostRoute);
  WriteLn;
  WriteLn('   Tests     Cases    Passed    Failed  PASTA/80      ir4c       Run     Total');
  WriteLn('--------  --------  --------  --------  --------  --------  --------  --------');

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

  WriteLn('--------  --------  --------  --------  --------  --------  --------  --------');
  Write('Total':8, (TotalP + TotalF):10, TotalP:10, TotalF:10);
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
  SingleOnly, WaitKey: Boolean;
  Filter: String;
  Dummy: Char;
begin
  InitSuites;
  ParseSelftestArgs(SingleOnly, WaitKey, Filter);
  if WaitKey then
  begin
    WriteLn('Press any key to start selftest...');
    Dummy := ReadKey;
  end;

  RunSuites(SingleOnly, Filter);
  PrintReport(SingleOnly, Filter);

  if WaitKey then
  begin
    WriteLn('Press any key to exit...');
    Dummy := ReadKey;
  end;
end;
