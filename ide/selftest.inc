{ selftest.inc - On-device PASTA/80 selftest runner for mcp }

const
  NumSuites = 7;

type
  TSuiteName = String[10];

var
  SuiteNames: array[1..NumSuites] of TSuiteName;
  SuiteExp: array[1..NumSuites] of Integer;
  SuitePassed: array[1..NumSuites] of Integer;
  SuiteFailed: array[1..NumSuites] of Integer;
  SuitePastaDSec: array[1..NumSuites] of Integer;
  SuiteIr4cDSec: array[1..NumSuites] of Integer;
  SuiteRunDSec: array[1..NumSuites] of Integer;
  SuiteRan: array[1..NumSuites] of Boolean;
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

procedure InitSuites;
begin
  SuiteNames[1] := 'core';     SuiteExp[1] := 1572;
  SuiteNames[2] := 'heap';     SuiteExp[2] := 26;
  SuiteNames[3] := 'files';    SuiteExp[3] := 194;
  SuiteNames[4] := 'more';     SuiteExp[4] := 49;
  SuiteNames[5] := 'params';   SuiteExp[5] := 6;
  SuiteNames[6] := 'sound';    SuiteExp[6] := 4;
  SuiteNames[7] := 'overlays'; SuiteExp[7] := 32;
end;

function StrStarts(var S: String; Prefix: TStr40): Boolean;
var
  I, LP: Integer;
begin
  LP := Length(Prefix);
  if Length(S) < LP then
  begin
    StrStarts := False;
    Exit;
  end;
  for I := 1 to LP do
  begin
    if S[I] <> Prefix[I] then
    begin
      StrStarts := False;
      Exit;
    end;
  end;
  StrStarts := True;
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

function ScrChar(X, Y: Integer): Char; external 'pas_scrchar';

procedure ReadScreenRow(Row, MaxCols: Integer; var S: String);
var
  Col, Spaces, Len, LastNonSpace: Integer;
  Ch: Char;
begin
  Ch := ScrChar(0, Row);
  if (Ch = ' ') or (Ch = #0) then
  begin
    SetLength(S, 0);
    Exit;
  end;

  Len := 0;
  LastNonSpace := 0;
  Spaces := 0;
  for Col := 0 to MaxCols - 1 do
  begin
    if Col > 0 then Ch := ScrChar(Col, Row);
    if Ch = #0 then Ch := ' ';
    if Ch = ' ' then
    begin
      Inc(Spaces);
      if Spaces > 3 then Break;
    end
    else
      Spaces := 0;
    if Len < 80 then
    begin
      Inc(Len);
      S[Len] := Ch;
      if Ch <> ' ' then
        LastNonSpace := Len;
    end;
  end;
  SetLength(S, LastNonSpace);
end;

procedure ScanScreenAssertions(var Passed, Failed: Integer; var Ok: Boolean);
var
  Row, V: Integer;
  Line: String;
  GotP, GotF: Boolean;
begin
  GotP := False;
  GotF := False;
  Passed := 0;
  Failed := 0;
  for Row := 0 to 59 do
  begin
    ReadScreenRow(Row, 80, Line);
    if StrStarts(Line, 'Passed assertions:') then
    begin
      if ParseTailInt(Line, 19, V) then
      begin
        Passed := V;
        GotP := True;
      end;
    end
    else if StrStarts(Line, 'Failed assertions:') then
    begin
      if ParseTailInt(Line, 19, V) then
      begin
        Failed := V;
        GotF := True;
      end;
    end;
  end;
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
  SuiteRan[Idx] := False;
  SuitePassed[Idx] := 0;
  SuiteFailed[Idx] := 0;
  SuitePastaDSec[Idx] := -1;
  SuiteIr4cDSec[Idx] := -1;
  SuiteRunDSec[Idx] := -1;

  SrcFile := TestDir;
  AppendLit(SrcFile, SuiteNames[Idx]);
  AppendLit(SrcFile, '.pas');
  if not FileExists(SrcFile) then
  begin
    SrcFile := '';
    AppendLit(SrcFile, SuiteNames[Idx]);
    AppendLit(SrcFile, '.pas');
  end;
  if not FileExists(SrcFile) then
  begin
    WriteLn('Missing: ', SrcFile);
    Exit;
  end;

  Ir4File := ReplaceExt(SrcFile, '.ir4');
  OutBin := '';
  AppendLit(OutBin, SuiteNames[Idx]);
  AppendLit(OutBin, BinExt);
  MakeUpperSidecar(SuiteNames[Idx], Sidecar);
  DeleteIfExists(Ir4File);
  DeleteIfExists(OutBin);
  if BinExt <> '.bin' then
    DeleteIfExists(Sidecar);

  StartSuiteTimer;
  WriteLn('Building ', SuiteNames[Idx], '...');
  Ok := RunPasta(SrcFile);
  SuitePastaDSec[Idx] := ReadSuiteDSec;
  if not Ok then
  begin
    WriteLn('Pascal compile failed: ', SuiteNames[Idx]);
    Exit;
  end;

  StartSuiteTimer;
  Ok := RunIr4c(Ir4File);
  SuiteIr4cDSec[Idx] := ReadSuiteDSec;
  DeleteIfExists(Ir4File);
  if not Ok then
  begin
    WriteLn('IR4 compile failed: ', SuiteNames[Idx]);
    Exit;
  end;

  Write(#12);
  if SuiteNames[Idx] = 'params' then
    Params := 'TIC TAC     TOE'
  else
    SetLength(Params, 0);
  StartSuiteTimer;
  RunBin(OutBin, '', Params);
  SuiteRunDSec[Idx] := ReadSuiteDSec;
  DeleteIfExists(OutBin);
  if BinExt <> '.bin' then
    DeleteIfExists(Sidecar);

  ScanScreenAssertions(P, F, Ok);
  if Ok then
  begin
    SuiteRan[Idx] := True;
    SuitePassed[Idx] := P;
    SuiteFailed[Idx] := F;
  end;
end;

procedure RunSelfTest;
var
  I, TotalP, TotalF, TotalExp, TotalPasta, TotalIr4c, TotalRun, RowTotal: Integer;
  SingleOnly, AllOk, MissingAny, WaitKey: Boolean;
  Filter: String;
  Dummy: Char;
begin
  InitSuites;
  SingleOnly := False;
  WaitKey := False;
  SetLength(Filter, 0);
  for I := 2 to ParamCount do
  begin
    if ParamStr(I) = '--wait' then
      WaitKey := True
    else
    begin
      SingleOnly := True;
      Filter := ParamStr(I);
    end;
  end;
  if WaitKey then
  begin
    WriteLn('Press any key to start selftest...');
    Dummy := ReadKey;
  end;

  for I := 1 to NumSuites do
  begin
    SuiteRan[I] := False;
    SuitePassed[I] := 0;
    SuiteFailed[I] := 0;
    SuitePastaDSec[I] := -1;
    SuiteIr4cDSec[I] := -1;
    SuiteRunDSec[I] := -1;
    if (not SingleOnly) or (SuiteNames[I] = Filter) then
      RunOneSuite(I);
  end;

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
    if (not SingleOnly) or (SuiteNames[I] = Filter) then
    begin
      TotalExp := TotalExp + SuiteExp[I];
      if SuitePastaDSec[I] >= 0 then
        TotalPasta := TotalPasta + SuitePastaDSec[I];
      if SuiteIr4cDSec[I] >= 0 then
        TotalIr4c := TotalIr4c + SuiteIr4cDSec[I];
      if SuiteRunDSec[I] >= 0 then
        TotalRun := TotalRun + SuiteRunDSec[I];
      if (SuitePastaDSec[I] < 0) and (SuiteIr4cDSec[I] < 0) and (SuiteRunDSec[I] < 0) then
        RowTotal := -1
      else
      begin
        RowTotal := 0;
        if SuitePastaDSec[I] >= 0 then RowTotal := RowTotal + SuitePastaDSec[I];
        if SuiteIr4cDSec[I] >= 0 then RowTotal := RowTotal + SuiteIr4cDSec[I];
        if SuiteRunDSec[I] >= 0 then RowTotal := RowTotal + SuiteRunDSec[I];
      end;
      if SuiteRan[I] then
      begin
        Write(SuiteNames[I]:8, (SuitePassed[I] + SuiteFailed[I]):10,
              SuitePassed[I]:10, SuiteFailed[I]:10);
        WriteDSecCol(SuitePastaDSec[I]);
        WriteDSecCol(SuiteIr4cDSec[I]);
        WriteDSecCol(SuiteRunDSec[I]);
        WriteDSecCol(RowTotal);
        WriteLn;
        TotalP := TotalP + SuitePassed[I];
        TotalF := TotalF + SuiteFailed[I];
      end
      else
      begin
        Write(SuiteNames[I]:8, '       ???       ???       ???');
        WriteDSecCol(SuitePastaDSec[I]);
        WriteDSecCol(SuiteIr4cDSec[I]);
        WriteDSecCol(SuiteRunDSec[I]);
        WriteDSecCol(RowTotal);
        WriteLn;
        MissingAny := True;
      end;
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
  if WaitKey then
  begin
    WriteLn('Press any key to exit...');
    Dummy := ReadKey;
  end;
end;
