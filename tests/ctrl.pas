program Ctrl;

{$a+}
{$m 2048}

type
  TIntArray100 = array[0..99] of Integer;

  TPoint = record
    X, Y: Integer;
  end;

  Wide = 0 .. 30000;

var
  X: Integer;
  C: Char;

  GlobalIntArray: TIntArray100;

  W: Wide;
  B: Byte;
  I: Integer;

procedure TestComment;
var
  I: Integer;
begin
  WriteLn('--- TestComment ---');

  I := 0;
  (* I := 1; *)
  Assert(I = 0);
  (* Left *) I := 1; (* Right *)
  Assert(I = 1);
  I (* Oh *) := (* no! *) 2;
  Assert(I = 2);
  (* This is a nasty one ) * ) I := 3; *)
  Assert(I = 2);
  (*) I := 3; (* This is no less nasty. *)
  Assert(I = 2);
  (*x) I := 3; (* And don't get me started on this one. *)
  Assert(I = 2);
  (* Nested (* comments don't work either. I := 4; *)
  Assert(I = 2);
  (**) I := I + 1; (* *) I := I + 1; (***)
  Assert(I = 4);
  (*
   I := 5;
  *)
  Assert(I = 4);
  { I := 5 }
  Assert(I = 4);
  { (* Different comment types can be nested. *) }
  (* { Different comment types can be nested. } *)
  { *) Different comment types can't be mixed.   }
  (* } Different comment types can't be mixed.  *)

  I := 0;
  // And we support C-style comments, too!
  // Inc(I);
  Inc(I); // They can follow an instruction.
  // They can also be empty, apparently.
  //
  Inc(I);

  Assert(I = 2);
end;

const Dummy2 = 0;

overlay procedure NoParamProc;
begin
  X := 1234;
end;

overlay function NoParamFunc: Integer;
begin
  NoParamFunc := 5678;
end;

overlay procedure SumProc(A, B: Integer);
begin
  X := A + B;
end;

overlay function SumFunc(A, B: Integer): Integer;
begin
  SumFunc := A + B;
end;

overlay procedure TestProcFunc;
var
  J: Integer;

  function MulFunc(P, Q: Integer): Integer;
  begin
    MulFunc := P * Q;
  end;

  function MulAddFunc(P, Q, R: Integer): Integer;
  begin
    MulAddFunc := P * Q + R;
  end;

  procedure TestProcExit(var I: Integer);
  begin
    I := 1111;
    Exit;
    I := -1;
  end;

  function TestFuncExit: Integer;
  begin
    TestFuncExit := 2222;
    Exit;
    TestFuncExit := -1;
  end;

  function TestFuncExitWithResult: Integer;
  begin
    TestFuncExitWithResult := -1;
    Exit(3333);
    TestFuncExitWithResult := -2;
  end;

  function HelloFunc: string;
  begin
    HelloFunc := 'Hello, World!';
  end;

begin
  WriteLn('--- TestProcFunc ---');

  NoParamProc;
  Assert(X = 1234);

  J := NoParamFunc;
  Assert(J = 5678);

  SumProc(123, 456);
  Assert(X = 579);

  J := SumFunc(123, 456);
  Assert(J = 579);

  J := MulFunc(100, 200);
  Assert(J = 20000);

  J := MulAddFunc(2, 3, 4);
  Assert(J = 10);

  TestProcExit(J);
  Assert(J = 1111);
  Assert(TestFuncExit = 2222);
  Assert(TestFUncExitWithResult = 3333);

  X := 0;
  J := 0;

  // Ignore results for different types
  MulFunc(6, 7);
  Assert(True);
  HelloFunc;
  Assert(True);
  Copy('Hello, World!', 8, 5);
  Assert(True);
end;

overlay procedure AddPoints1(P, Q: TPoint; var R: TPoint);
begin
  R.X := P.X + Q.X;
  R.Y := P.Y + Q.Y;

  P.X := 0;
  P.Y := 0;
  Q.X := 0;
  Q.Y := 0;
end;

overlay function AddPoints2(P, Q: TPoint): TPoint;
begin
  AddPoints2.X := P.X + Q.X;
  AddPoints2.Y := P.Y + Q.Y;

  P.X := 0;
  P.Y := 0;
  Q.X := 0;
  Q.Y := 0;
end;

overlay function ReverseArray(A: TIntArray100; Count: Integer): TIntArray100;
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
  begin
    ReverseArray[I] := A[Count - I - 1];
    A[Count - I - 1] := 0;
  end;
end;

overlay procedure TestComplexParams;
var
  P, Q, R: TPoint;
  A, B: TIntArray100;
  I: Integer;
begin
  WriteLn('--- TestComplexParams ---');

  P.X := 1;
  P.Y := 2;
  Q.X := 3;
  Q.Y := 4;

  AddPoints1(P, Q, R);

  Assert(R.X = 4);
  Assert(R.Y = 6);

  Assert(P.X = 1);
  Assert(P.Y = 2);
  Assert(Q.X = 3);
  Assert(Q.Y = 4);

  R.X := 0;
  R.Y := 0;

  R := AddPoints2(P, Q);

  Assert(R.X = 4);
  Assert(R.Y = 6);

  Assert(P.X = 1);
  Assert(P.Y = 2);
  Assert(Q.X = 3);
  Assert(Q.Y = 4);

  for I := 0 to 99 do
    A[I] :=  2 * I;

  B := ReverseArray(A, 100);

  for I := 0 to 99 do
  begin
    Assert(A[I] = 2 * I);
    Assert(B[99 - I] = 2 * I);
  end;
end;

overlay procedure SwapInteger(var X, Y: Integer);
var
  Z: Integer;
begin
  Z := X;
  X := Y;
  Y := Z;
end;

overlay procedure SwapBoolean(var X, Y: Boolean);
var
  Z: Boolean;
begin
  Z := X;
  X := Y;
  Y := Z;
end;

overlay procedure SwapRecord(var R: TPoint);
var
  Z: Integer;
begin
  Z := R.X;
  R.X := R.Y;
  R.Y := Z;
end;

overlay procedure Sort(var A: TIntArray100; Count: Integer);
var
  I, J: Integer;
  Changed: Boolean;
begin
  for I := Count - 1 downto 1 do
  begin
    Changed := False;
    for J := 0 to I - 1 do
    begin
      if (A[J] > A[J + 1]) then
      begin
        SwapInteger(A[J], A[J + 1]);
        Changed := True;
      end;
    end;
    if not Changed then Exit;
  end;
end;

overlay procedure TestSort(var Numbers: TIntArray100; Count: Integer);
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    Numbers[I] := Random(Count);

  Sort(Numbers, Count);

  I := 1;
  while I < Count do
  begin
    if Numbers[I - 1] > Numbers[I] then Break;
    I := I + 1;
  end;
  Assert(I = Count);
end;

overlay procedure TestVarParams;
var
  I, J: Integer;
  B, C: Boolean;
  LocalIntArray: TIntArray100;
  R: TPoint;
begin
  WriteLn('--- TestVarParams ---');
  WriteLn('(Might take a while.)');

  I := 1234;
  J := 5678;
  SwapInteger(I, J);
  Assert(I = 5678);
  Assert(J = 1234);

  B := True;
  C := False;
  SwapBoolean(B, C);
  Assert(not B);
  Assert(C);

  R.X := 4444;
  R.Y := 8888;
  SwapRecord(R);
  Assert(R.X = 8888);
  Assert(R.Y = 4444);

  TestSort(GlobalIntArray, 100);
  TestSort(LocalIntArray, 100);
end;

overlay function Fibonacci(I: Integer): Integer;
begin
  if I = 0 then
    Fibonacci := 0
  else if I = 1 then
    Fibonacci := 1
  else
    Fibonacci := Fibonacci(I - 1) + Fibonacci(I - 2);
end;

overlay function Factorial(I: Integer): Integer;
begin
  if I = 1 then
    Factorial := I
  else
    Factorial := I * Factorial(I - 1);
end;

overlay procedure TestRecursion;
begin
  WriteLn('--- TestRecursion ---');

  WriteLn('(Might take even longer.)');

  Assert(Fibonacci(23) = 28657);
  Assert(Factorial(7) = 5040);
end;

procedure F1; forward;

procedure F2(X, Y: Integer; var Z: Integer); forward;

function F3(X, Y: Integer): Integer; forward;

procedure TestForward;
var
  Z: Integer;
begin
  WriteLn('--- TestForward ---');

  Z := -1;
  F1;
  Assert(Z = -1);
  F2(11, 22, Z);
  Assert(Z = 33);
  Z := F3(33, 44);
  Assert(Z = 77);
end;

procedure F1;
begin
end;

procedure F2;
begin
  Z := X + Y;
end;

function F3;
begin
  F3 := X + Y;
end;

overlay procedure TestIfThen;
var
  I, J: Integer;
begin
  WriteLn('--- TestIfThen ---');

  I := 0;
  J := 0;

  if True then I := 1;
  J := 1;
  Assert(I = 1);
  Assert(J = 1);

  if False then I := 2;
  J := 2;
  Assert(I = 1);
  Assert(J = 2);
end;

overlay procedure TestIfThenElse;
var
  I, J: Integer;
begin
  WriteLn('--- TestIfThenElse ---');

  I := 0;
  J := 0;

  if True then I := 1 else I := 2;
  J := 1;
  Assert(I = 1);
  Assert(J = 1);

  if False then I := 3 else I := 4;
  J := 2;
  Assert(I = 4);
  Assert(J = 2);
end;

overlay procedure TestIfBlocks;
var
  I, J: Integer;
begin
  WriteLn('--- TestIfBlocks ---');

  I := 0;
  J := 0;

  if True then
  begin
    I := 1;
  end
  else
  begin
    I := 2;
  end;
  J := 1;
  Assert(I = 1);
  Assert(J = 1);

  if False then
  begin
    I := 3;
  end
  else
  begin
    I := 4;
  end;
  J := 2;
  Assert(I = 4);
  Assert(J = 2);
end;

overlay procedure TestGoto;
label
  Foo, Bar, 123, 456, 789, Loop;
var
  S: string[255];
  I: Integer;
begin
  S := 'A';

  goto Foo;

  S := S + '1';

  Bar:
    S := S + 'C';
    goto 123;

  S := S + '2';

  Foo:
    S := S + 'B';
    goto Bar;

  S := S + '3';

  123:
    S := S + 'D';

  Assert(S = 'ABCD');

  S := '';

  goto 456;

  S := S + 'X';

  456: begin
    S := S + 'Y';
  end;

  S := S + 'Z';

  Assert(S = 'YZ');

  S := '';

  goto 789;

  S := S + 'X';

  begin
    789: S := S + 'Y';
  end;

  S := S + 'Z';

  Assert(S = 'YZ');

  I := 0;
  Loop:
    I := I + 1;
    if I < 10 then goto Loop;

  Assert(I = 10);
end;

overlay procedure TestCase;
var
  I: Integer;
  S: String[255];
begin
  WriteLn('--- TestCase ---');

  S := '';

  for I := -1 to 12 do
  begin
    Write(I, ' is ');

    case I of
      -1:         begin WriteLn('negative'); S := S + '-'; end;
      0:          begin WriteLn('nothing'); S := S + 'n'; end;
      2..3, 5, 7: begin WriteLn('prime'); S := S + 'p'; end;
      4, 9:       begin WriteLn('square'); S := S + 's'; end;
      10:         begin WriteLn('two hands'); S := S + 'h'; end;
      12:         begin Writeln('a dozen'); S := S + 'd'; end;
    else
      WriteLn('just that');
      S := S + 't';
    end;
  end;

  WriteLn;

  Assert(S = '-ntppsptptshtd');

  S := 'ZX Spectrum+ 128K';

  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      'A'..'Z':   C := Char(Ord(S[I]) + 32);
      'a'..'z':   C := Char(Ord(S[I]) - 32);
    end;

    Write(C);
    S[I] := C;
  end;

  WriteLn;

  Assert(S = 'zx sPECTRUM+ 128k');

  // These check the optional semicolon at the end. They just need to compile.
  case I of
    0: WriteLn('No');
    1: WriteLn('Yes')
  end;

  case I of
    0: WriteLn('No');
    1: WriteLn('Yes')
  else
    WriteLn('Error')
  end;
end;

overlay procedure TestWhile;
var
  I, J, K: Integer;
begin
  WriteLn('--- TestWhile ---');

  I := 0;
  while False do
  begin
    I := I + 1;
  end;

  Assert(I = 0);

  I := 0; J := 0;
  while J < 10 do
  begin
    J := J + 1;
    I := I + J;
  end;

  Assert(I = 55);
  Assert(J = 10);

  I := 0;
  J := 0;
  while J < 10 do
  begin
    J := J + 1;
    K := 0;
    while K < 20 do
    begin
      K := K + 1;
      I := I + J * K;
    end;
  end;

  Assert(I = 11550);
  Assert(J = 10);
  Assert(K = 20);

  I := 0; J := 0;
  while J < 10 do
  begin
    J := J + 1;
    if J = 4 then Continue;
    if J = 8 then Break;
    I := I + J;
  end;

  Assert(I = 24);
  Assert(J = 8);
end;

overlay procedure TestRepeat;
var
  I, J, K: Integer;
begin
  WriteLn('--- TestRepeat ---');

  repeat
    (* Empty *)
  until True;

  Assert(True);

  I := 0;
  repeat
    I := I + 1;
  until True;

  Assert(I = 1);

  I := 0; J := 0;
  repeat
    J := J + 1;
    I := I + J;
  until J = 10;

  Assert(I = 55);
  Assert(J = 10);

  I := 0;
  J := 0;
  repeat
    J := J + 1;
    K := 0;
    repeat
      K := K + 1;
      I := I + J * K;
    until K = 20;
  until J = 10;

  Assert(I = 11550);
  Assert(J = 10);
  Assert(K = 20);

  I := 0; J := 0;
  repeat
    J := J + 1;
    if J = 4 then Continue;
    if J = 8 then Break;
    I := I + J;
  until J = 10;

  Assert(I = 24);
  Assert(J = 8);
end;

overlay procedure TestForInteger;
var
  I, J, K: Integer;
  B: Boolean;
  C: Char;
begin
  WriteLn('--- TestForInteger ---');

  I := 0; J := 0;
  for J := 1 to 0 do
  begin
    I := I + J;
  end;

  Assert(I = 0);
  Assert(J = 1);

  I := 0; J := 0;
  for J := 0 downto 1 do
  begin
    I := I + J;
  end;

  Assert(I = 0);
  Assert(J = 0);

  I := 0; J := 0;
  for J := 1 to 10 do
  begin
    I := I + J;
  end;

  Assert(I = 55);
  Assert(J = 10);

  I := 0; J := 10;
  for J := 10 downto 1 do
  begin
    I := I + J;
  end;

  Assert(I = 55);
  Assert(J = 1);

  I := 0;
  J := 0;
  for J := 1 to 10 do
  begin
    K := 0;
    for K := 1 to 20 do
    begin
      I := I + J * K;
    end;
  end;

  Assert(I = 11550);
  Assert(J = 10);
  Assert(K = 20);

  I := 0; J := 0;
  for J := 1 to 10 do
  begin
    if J = 4 then Continue;
    if J = 8 then Break;
    I := I + J;
  end;

  Assert(I = 24);
  Assert(J = 8);

  K := 0;
  for I := 10 downto 1 do
    for J := 0 to I - 1 do
      K := K + I * J;

  Assert(K = 1320);

  // Ticket #32
  J := 11;
  K := 0;
  for I := 2 to J - 1 do
    K := K + I;

  Assert(K = 54);
end;

overlay procedure TestForBoolean;
var
  I, J: Integer;
  B: Boolean;
  C: Char;
begin
  WriteLn('--- TestForBoolean ---');

  I := 0;
  for B := False to True do
  begin
    if not B then I := 1 else I := I * 2;
  end;

  Assert(B);
  Assert(I = 2);

  I := 0;
  for B := True downto False do
  begin
    if B then I := 1 else I := I * 2;
  end;

  Assert(not B);
  Assert(I = 2);
end;

overlay procedure TestForChar;
var
  I, J: Integer;
  C: Char;
begin
  WriteLn('--- TestForChar ---');

  I := 0; J := 0;
  for C := 'A' to 'Z' do
  begin
    J := J + 1;
    I := I + J * Ord(C);
  end;

  Assert(C = 'Z');
  Assert(I = 28665);
  Assert(J = 26);

  I := 0; J := 0;
  for C := 'Z' downto 'A' do
  begin
    J := J + 1;
    I := I + J * Ord(C);
  end;

  Assert(C = 'A');
  Assert(I = 25740);
  Assert(J = 26);
end;

type
  WithRec = record
    A, B: Real;
  end;

var
  WithC: WithRec;
  WithD: ^WithRec;

overlay procedure TestWith;
var
  A, B, I, J, K: Integer;
  R: WithRec;
  S: array[0..19] of WithRec;
begin
  WriteLn('--- TestWith ---');

  WithD := Ptr(Addr(WithC));

  A := 1;
  B := 2;

  with WithC do
  begin
    A := 3.0;
  end;

  with WithD^ do
  begin
    B := 4.0;
  end;

  with R do
  begin
    A := 5.0;
    B := 6.0;
  end;

  I := 2; J := 3; K := 4;
  with S[I * J + K] do
  begin
    A := 7.0;
    B := 8.0;
  end;

  Assert(A = 1);
  Assert(B = 2);

  Assert(WithC.A = 3.0);
  Assert(WithC.B = 4.0);

  Assert(R.A = 5.0);
  Assert(R.B = 6.0);

  Assert(S[I * J + K].A = 7.0);
  Assert(S[I * J + K].B = 8.0);
end;

overlay procedure TestDirectives;
var
  B: Boolean;
  I: Integer;
begin
  WriteLn('--- TestDirectives ---');

  I := 0;

  // Check simple cases for undefined symbol
  {$ifdef abc}
    Assert(False);
  {$endif}

  {$ifdef abc}
    Assert(False);
  {$else}
    Inc(I);
  {$endif}
  Assert(I = 1);

  {$ifndef abc}
    Inc(I);
  {$else}
    Assert(False);
  {$endif}
  Assert(I = 2);

  // Check simple cases for defined symbol
  {$define abc}

  {$ifdef abc}
    Inc(I);
  {$endif}
  Assert(I = 3);

  {$ifdef abc}
    Inc(I);
  {$else}
    Assert(False);
  {$endif}
  Assert(I = 4);

  {$ifndef abc}
    Assert(False);
  {$else}
    Inc(I);
  {$endif}
  Assert(I = 5);

  // Undefine symbol again
  {$undef abc}

  {$ifdef abc}
    Assert(False);
  {$endif}

  // (Un)define must have no effect in inactive branches
  {$define foo}

  {$ifdef xyz}
    Assert(False);
    {$undef foo}
    {$define bar}
  {$endif}

  {$ifdef foo}
    Inc(I);
  {$endif}
  Assert(I = 6);

  {$ifdef bar}
    Assert(False);
  {$endif}

  // Check nested cases
  {$define abc}

  {$ifdef abc}
    {$ifdef xyz}
      Assert(False);
    {$else}
      Inc(I);
    {$endif}
    Inc(I);
  {$endif}
  Assert(I = 8);

  {$ifdef abc}
    {$ifndef xyz}
      Inc(I);
    {$else}
      Inc(I);
    {$endif}
    Inc(I);
  {$endif}
  Assert(I = 10);

  // Check alternative syntax
  (*$define gabbahey*)

  (*$ifdef gabbahey*)
    B := True;
  (*$else*)
    B := False;
  (*$endif*)
  Assert(B);

  // Check PASTA/80 compiler
  {$ifdef pasta}
    Inc(I);
    Write('This is PASTA/80 for ');
  {$else}
    Assert(False);
  {$endif}
  Assert(I = 11);

  // Check target system
  {$ifdef sys_cpm}
    Inc(I);
    Write('CP/M');
  {$else}
    {$ifdef sys_agon}
      Inc(I);
      Write('Agon Light/Console8');
    {$else}
      {$ifdef sys_zxnext}
        Inc(I);
        Write('ZX Spectrum Next');
      {$else}
        {$ifdef sys_zx128}
          Inc(I);
          Write('ZX Spectrum 128K');
        {$else}
          {$ifdef sys_zx48}
            Inc(I);
            Write('ZX Spectrum 48K');
          {$else}
            {$ifdef sys_ir4}
              Inc(I);
              Write('IR4th');
            {$else}
              Write('unknown machine');
            {$endif}
          {$endif}
        {$endif}
      {$endif}
    {$endif}
  {$endif}
  Assert(I = 12);

  Write(' running on ');

  // Check target CPU
  {$ifdef cpu_z80n}
    Inc(I);
    WriteLn('a Z80N.');
  {$else}
    {$ifdef cpu_ez80}
      Inc(I);
      WriteLn('an eZ80.');
    {$else}
      {$ifdef cpu_z80}
        Inc(I);
        WriteLn('a good old Z80.');
      {$else}
        {$ifdef sys_ir4}
          Inc(I);
          WriteLn('an IR4th target.');
        {$else}
          Assert(False);
          WriteLn('unknown CPU');
        {$endif}
      {$endif}
    {$endif}
  {$endif}
  Assert(I = 13); // Lucky number
end;

(* A for loop over a Byte variable used to compare the byte sized loop
   variable against the 16 bit final value in every step. With a final value
   outside 0..255 the exit condition could never be met and the loop ran
   forever. Issue #162. Like Turbo Pascal 3, the loop now computes the number
   of iterations up front, in 16 bit and from the untruncated start value, and
   lets the loop variable wrap around. The expected values were checked on a
   real TP3. Issue #163. *)
procedure TestForByteLimit;
var
  Count: Byte;
  Last, Iterations: Integer;
begin
  WriteLn('--- TestForByteLimit ---');

  I := -1;
  W := 0;
  for B := 3 downto I do
    W := W + 1;
  Assert(W = 5);
  Assert(B = 255);

  I := 300;
  W := 0;
  for B := 250 to I do
    W := W + 1;
  Assert(W = 51);
  Assert(B = 44);

  W := 0;
  for B := 0 to 260 do
    W := W + 1;
  Assert(W = 261);

  Count := 0;
  W := 0;
  for B := Count - 1 downto 0 do
    W := W + 1;
  Assert(W = 0);

  (* 65536 iterations, one more than fits into the 16 bit count. *)
  Iterations := 0;
  Last := 0;
  for I := -32768 to 32767 do
  begin
    Iterations := Iterations + 1;
    Last := I;
  end;
  if SizeOf(Integer) = 2 then
    Assert(Iterations = 0)
  else
    Assert((Iterations div 4 = 16384) and (Iterations mod 4 = 0));
  Assert(Last = 32767);
  Assert(I = 32767);
end;

(* Include directive including some edge cases that used to fail (#173). *)
procedure TestIncludeDirective;
var
  I: Integer;
begin
  WriteLn('--- TestIncludeDirective ---');

  I := 0;
  {$I more.inc}
  Assert(I = 1);
  {$i more.inc}
  Assert(I = 2);

  // An include directive followed by more text on the same line used to break,
  // because the scanner read the next character before opening the include.
  // A comment swallowed the whole include file, anything else was glued to its
  // first token.

  {$I more.inc}{ comment right after the include }
  Assert(I = 3);
  {$I more.inc}(* comment right after the include *)
  Assert(I = 4);
  (*$I more.inc*){ comment right after the include }
  Assert(I = 5);
  {$I more.inc}I := I + 4;
  Assert(I = 10);
end;

type
  TConstRec = record
    A, B: Integer;
    Name: String[8];
  end;
  PConstRec = ^TConstRec;
  TConstArr = array[1..4] of Integer;
  TConstSet = set of 0..31;
  TStr5 = String[5];

function ConstFwdLen(const S: String): Integer; forward;

function ConstFwdLen;
begin
  ConstFwdLen := Length(S);
end;

function ConstStrClamp(const S: TStr5): String;
begin
  ConstStrClamp := S;
end;

function ConstSumRec(const R: TConstRec): Integer;
begin
  with R do
    ConstSumRec := A + B + Length(Name);
end;

function ConstSumArr(const A: TConstArr): Integer;
var
  K, Sum: Integer;
begin
  Sum := 0;
  for K := 1 to 4 do Sum := Sum + A[K];
  ConstSumArr := Sum;
end;

function ConstSetHas(const S: TConstSet; const V: Integer): Boolean;
begin
  ConstSetHas := V in S;
end;

procedure ConstMutatePointee(const P: PConstRec; const Delta: Integer);
begin
  P^.A := P^.A + Delta;
end;

function ConstMoveHead(const S: String): Char;
var
  Buf: array[0..7] of Char;
begin
  Move(S[1], Buf[0], 3);
  ConstMoveHead := Buf[2];
end;

function ConstOuterNested(const S: String): Integer;
  function Inner: Integer;
  begin
    Inner := Length(S) + Ord(S[1]);
  end;
begin
  ConstOuterNested := Inner;
end;

procedure TestConstParams;
var
  S: String;
  R: TConstRec;
  P: PConstRec;
  Arr: TConstArr;
  St: TConstSet;
begin
  WriteLn('--- TestConstParams ---');

  S := 'Hello';
  Assert(ConstFwdLen(S) = 5);
  Assert(ConstFwdLen('World!') = 6);
  Assert(ConstFwdLen(S + '!') = 6);
  Assert(ConstFwdLen('Z') = 1);
  Assert(ConstStrClamp('0123456789') = '01234');

  R.A := 10; R.B := 20; R.Name := 'ABC';
  Assert(ConstSumRec(R) = 33);
  New(P);
  P^.A := 10;
  ConstMutatePointee(P, 7);
  Assert(P^.A = 17);
  Dispose(P);

  Arr[1] := 1; Arr[2] := 2; Arr[3] := 3; Arr[4] := 4;
  Assert(ConstSumArr(Arr) = 10);

  St := [3, 7, 15];
  Assert(ConstSetHas(St, 7));
  Assert(not ConstSetHas(St, 8));

  Assert(ConstMoveHead('ABCDE') = 'C');
  Assert(ConstOuterNested('AB') = 2 + Ord('A'));
end;

type
  TByteAlias = Byte;

procedure BumpInt(var V: Integer);
begin
  V := V + 10;
end;

procedure FlipBool(var V: Boolean);
begin
  V := not V;
end;

procedure BumpByte(var V: Byte);
begin
  V := V + 1;
end;

{$hot}
function HotNestedCase(C: Char): Integer; forward;

function HotNestedCase;
begin
  case C of
    'A'..'Z', '_':
      case C of
        'A', 'E': HotNestedCase := 1;
        '_':      HotNestedCase := 2;
      else
        HotNestedCase := 3;
      end;
    '0'..'9': HotNestedCase := 4;
  else
    HotNestedCase := 0;
  end;
end;

{$hot}
function PromotedEscape(A, B: Integer; F: Boolean; U: Byte): Integer;
var
  L: TByteAlias;
begin
  A := A + 1;
  BumpInt(A);
  Inc(B, 5);
  FlipBool(F);
  L := 255;
  BumpByte(U);
  BumpByte(L);
  if F then PromotedEscape := A + B + U + L else PromotedEscape := -1;
end;

function ByteAliasWrap(U: Byte): Integer;
var
  L: TByteAlias;
  Sum: Integer;
begin
  Sum := U;
  for L := 254 to 257 do
    Sum := Sum + L;
  ByteAliasWrap := Sum;
end;

procedure TestPromotedAndHot;
const
  C32 = 32;
var
  N: Integer;
begin
  WriteLn('--- TestPromotedAndHot ---');

  Assert(HotNestedCase('A') = 1);
  Assert(HotNestedCase('_') = 2);
  Assert(HotNestedCase('Z') = 3);
  Assert(HotNestedCase('7') = 4);
  Assert(HotNestedCase('!') = 0);

  Assert(PromotedEscape(3, 4, False, 255) = 23);
  Assert(PromotedEscape(3, 4, True, 255) = -1);
  Assert(PromotedEscape(1, 2, False, -2) = 274);

  Assert(ByteAliasWrap(-1) = 765);
  Assert(ByteAliasWrap(257) = 511);

  N := -C32;
  Assert(N = -32);
  Assert(-N = C32);
end;

{$i report.inc}

begin
  {$ifdef SYS_ZXNEXT}
  SetCpuSpeed(3);
  {$endif}

  WriteLn('*** PASTA/80 Test Suite (ctrl) ***');
  WriteLn;

  TestComment;
  TestDirectives;

  TestProcFunc;
  TestComplexParams;
  TestVarParams;
  TestRecursion;
  TestForward;

  TestIfThen;
  TestIfThenElse;
  TestIfBlocks;

  TestGoto;
  TestCase;

  TestWhile;
  TestRepeat;
  TestForInteger;
  TestForBoolean;
  TestForChar;

  TestWith;

  (* Additional 'with' tests for level 1 *)
  with WithC do
  begin
    A := 9.0;
    B := 10.0;
  end;
  Assert(WithC.A = 9.0);
  Assert(WithC.B = 10.0);

  TestForByteLimit;
  TestIncludeDirective;
  TestConstParams;
  TestPromotedAndHot;

  ReportAssertions;

  {$ifdef OPT_PRINTER}
    {$ifdef SYS_AGON}
      inline($3e / $00 / $d3 / $00);
    {$endif}
    {$ifdef SYS_ZXNEXT}
      inline($dd / $00);
    {$endif}
    {$ifdef SYS_ZX128}
      inline($3e / $00 / $d3 / $1f);
    {$endif}
  {$endif}
end.
