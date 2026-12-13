{ chain.inc - Shared DOLCE.CHN / DOLCE.RES chain-loader protocol for pano and selftest }

const
  ChainMaxSteps = 6;

type
  TChainStep = record
    Kind: Char;
    Cmd: TStr64;
    Args: String;
  end;

  TChainResult = record
    Count: Integer;
    ExitCode: array[1..ChainMaxSteps] of Integer;
    DSec: array[1..ChainMaxSteps] of Integer;
  end;

var
  ChainSteps: array[1..ChainMaxSteps] of TChainStep;
  ChainCount: Integer;

function ChainFileName: String;
begin
  ChainFileName := RootDir + 'DOLCE.CHN';
end;

function ChainResName: String;
begin
  ChainResName := RootDir + 'DOLCE.RES';
end;

procedure ChainBegin;
begin
  ChainCount := 0;
end;

procedure ResolveArm64Chain(var Cmd, Args: String);
var
  Ir4Path, FullArgs: String;
begin
  if (Cmd = 'pano') or (Cmd = 'pano.bin') then
  begin
    Cmd := './build/ir4c';
    FullArgs := '--run --quiet -o build/pano_arm64.bin -I pasta84/rtl pasta84/ide/pano.i4g -- ';
    AppendVar(FullArgs, Args);
    Args := FullArgs;
  end
  else if (Cmd = 'selftest') or (Cmd = 'selftest.bin') then
  begin
    Cmd := './build/ir4c';
    FullArgs := '--run --quiet -o build/selftest_arm64.bin -I pasta84/rtl pasta84/selftest.i4g -- ';
    AppendVar(FullArgs, Args);
    Args := FullArgs;
  end
  else if (Cmd = 'pasta80') or (Cmd = 'pasta80.bin') then
    Cmd := './pasta84/pasta80'
  else if (Cmd = 'ir4c') or (Cmd = 'ir4c.bin') then
    Cmd := './build/ir4c'
  else if HasExt(Cmd, '.bin') then
  begin
    Ir4Path := ReplaceExt(Cmd, '.i4g');
    if (not FileExists(ReplaceExt(Cmd, '.pas'))) and FileExists(ReplaceExt(Cmd, '.ir4')) then
      Ir4Path := ReplaceExt(Cmd, '.ir4');
    FullArgs := '--run --quiet -o ';
    AppendVar(FullArgs, Cmd);
    AppendLit(FullArgs, ' -I pasta84/rtl ');
    AppendVar(FullArgs, Ir4Path);
    if Args <> '' then
    begin
      AppendLit(FullArgs, ' -- ');
      AppendVar(FullArgs, Args);
    end;
    Cmd := './build/ir4c';
    Args := FullArgs;
  end;
end;

procedure ChainStep(Kind: Char; Cmd, Args: String);
begin
  if ChainCount >= ChainMaxSteps then Exit;
  if HasSystemTarget(SystemTargetArm64) and (Cmd <> '') then
    ResolveArm64Chain(Cmd, Args);
  ChainCount := ChainCount + 1;
  ChainSteps[ChainCount].Kind := Kind;
  ChainSteps[ChainCount].Cmd := Cmd;
  ChainSteps[ChainCount].Args := Args;
end;

procedure ChainCommit;
var
  T: Text;
  I: Integer;
  Line: String;
begin
  Assign(T, ChainFileName);
  Rewrite(T);
  for I := 1 to ChainCount do
  begin
    Line := ChainSteps[I].Kind;
    if ChainSteps[I].Cmd <> '' then
    begin
      AppendLit(Line, ' ');
      AppendVar(Line, ChainSteps[I].Cmd);
      if ChainSteps[I].Args <> '' then
      begin
        AppendLit(Line, #9);
        AppendVar(Line, ChainSteps[I].Args);
      end;
    end;
    WriteLn(T, Line);
  end;
  Close(T);
end;

function ChainReadResults(var Res: TChainResult): Boolean;
var
  T: Text;
  Line, NumS: String;
  Sp, Code, V: Integer;
  Err: Byte;
begin
  Res.Count := 0;
  {$I-}
  Assign(T, ChainResName);
  Reset(T);
  Err := IOResult;
  {$I+}
  if Err <> 0 then
  begin
    ChainReadResults := False;
    Exit;
  end;

  {$I-}
  while (not Eof(T)) and (Res.Count < ChainMaxSteps) do
  begin
    ReadLn(T, Line);
    if Line <> '' then
    begin
      Res.Count := Res.Count + 1;
      Sp := Pos(' ', Line);
      if Sp > 0 then
      begin
        NumS := Copy(Line, 1, Sp - 1);
        Val(NumS, V, Code);
        if Code <> 0 then V := -1;
        Res.ExitCode[Res.Count] := V;
        NumS := Copy(Line, Sp + 1, Length(Line) - Sp);
        Val(NumS, V, Code);
        if Code <> 0 then V := -1;
        Res.DSec[Res.Count] := V;
      end
      else
      begin
        Val(Line, V, Code);
        if Code <> 0 then V := -1;
        Res.ExitCode[Res.Count] := V;
        Res.DSec[Res.Count] := -1;
      end;
    end;
  end;
  Close(T);
  Erase(T);
  Err := IOResult;
  {$I+}
  ChainReadResults := Res.Count > 0;
end;

procedure ChainPastaParams(var InFile, Params: String);
begin
  Params := '--errfile ';
  AppendLit(Params, ErrFile);
  AppendLit(Params, ' ');
  AppendVar(Params, InFile);
end;

procedure ChainIr4cParams(var InFile, OutB, Params: String);
begin
  Params := '--errfile ';
  AppendLit(Params, ErrFile);
  AppendLit(Params, ' ');
  AppendVar(Params, Ir4cFlags);
  AppendVar(Params, OutB);
  AppendLit(Params, ' ');
  AppendVar(Params, InFile);
end;
