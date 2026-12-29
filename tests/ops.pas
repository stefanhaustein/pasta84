program Ops;

{$a+}
{$m 2048}

const
  NumberOfTheBeast = 666;

  MyPi = 3.1415;
  MyNegPi = -3.1415;

  MyTypedPi: Real = 3.1415;
  MyTypedNegPi: Real = -3.1415;

  NotTrue = False;

  FortyTwo: Integer = 42;

  NotTrueEither: Boolean = False;

  ThreeByThree: array[0..2] of array[0..2] of Integer = (
    (1, 2, 3),
    (4, 5, 6),
    (7, 8, 9)
  );

  SingleFloat: Real = 1.23456789;

  FloatArray: array[1..5] of Real = (1.0, 2.0, 3.0, 4.0, 5.0);

type
  Small = 10 .. 20;     { one byte wide }
  Wide  = 0 .. 30000;   { two bytes wide }
{$ifndef SYS_IR4}
  Str255 = string[255];
{$endif}

var
  X, Y, Z: Integer;
  B: Boolean;
  C: Char;

  S: Small;
  W: Wide;
  By: Byte;
  I: Integer;

(* Overlay 0 *)

overlay procedure TestConstHelp(Expected: Integer);
const
  Global: Integer = 666;
begin
  Assert(Global = Expected);
  Global := Global + 1;
end;

overlay procedure TestConst;
const
  BinConst = %10101010;
  HexConst = $0F0F;
  PastaStr: String[8] = 'PASTA/80';
  PastaChr: array[0..7] of Char = 'PASTA/80';
  MessyStr = 'P'#65#$53'C'#01'L';
var
  I, J, BinVar, HexVar: Integer;
begin
  WriteLn('--- TestConst ---');

  Assert(NumberOfTheBeast = 666);
  Assert(not NotTrue);

  Assert(not NotTrueEither);
  NotTrueEither := True;
  Assert(NotTrueEither);

  Assert(FortyTwo = 42);
  FortyTwo := 43;
  Assert(FortyTwo = 43);

  for I := 0 to 2 do
    for J := 0 to 2 do
      Assert(ThreeByThree[I][J] = 1 + I * 3 + J);

  TestConstHelp(666);
  TestConstHelp(667);
  TestConstHelp(668);

  Assert(MyPi = 3.1415);

  Assert(SingleFloat = 1.23456789);

  for I := 1 to 5 do
    Assert(FloatArray[I] = I);

  Assert(BinConst = 170);
  Assert(HexConst = 3855);

  BinVar := %01010101;
  HexVar := $ABCD;

  Assert(BinVar = 85);
  if SizeOf(Integer) = 2 then
    Assert(HexVar = -21555)
  else
    Assert(HexVar - 20000 = 23981);

  Assert(MyPi > 0);
  Assert(MyNegPi < 0);

  Assert(MyTypedPi > 0);
  Assert(MyTypedNegPi < 0);

  for I := 0 to 7 do
    Assert(PastaChr[I] = PastaStr[I + 1]);

  WriteLn(MessyStr);
  Assert(MessyStr = 'PASC'#1'L');
end;

overlay procedure TestAdd;
begin
  WriteLn('--- TestAdd ---');

  Assert(0 + 0 = 0);
  Assert(0 + 1 = 1);
  Assert(1 + 0 = 1);
  Assert(1 + 1 = 2);

  Assert(-2 + 1 = -1);
  Assert(-1 + 2 = 1);

  if SizeOf(Integer) = 2 then
    Assert(32767 + 1 = -32768)
  else
    Assert((32767 + 1) div 2 = 16384);
end;

overlay procedure TestSubtract;
begin
  WriteLn('--- TestSubtract ---');

  Assert(0 - 0 = 0);
  Assert(1 - 1 = 0);
  Assert(1 - 0 = 1);
  Assert(1 - 1 = 0);

  Assert(2 - 1 = 1);
  Assert(1 - 2 = -1);

  if SizeOf(Integer) = 2 then
    Assert(-32768 - 1 = 32767)
  else
    Assert((-32768 - 1) + 1 = -32768);
end;

overlay procedure TestMultiply;
begin
  WriteLn('--- TestMultiply ---');

  Assert(0 * 0 = 0);
  Assert(1 * 1 = 1);
  Assert(1 * 0 = 0);
  Assert(0 * 1 = 0);

  Assert(3 * 4 = 12);
  Assert(3 * -4 = -12);
  Assert(-3 * 4 = -12);
  Assert(-3 * -4 = 12);
end;

overlay procedure TestDivide;
begin
  WriteLn('--- TestDivide ---');

  Assert(0 div 1 = 0);
  Assert(1 div 1 = 1);

  Assert(10 div 5 = 2);
  Assert(10 div -5 = -2);
  Assert(-10 div 5 = -2);
  Assert(-10 div -5 = 2);
end;

overlay procedure TestModulus;
begin
  WriteLn('--- TestModulus ---');

  Assert(10 mod 1 = 0);
  Assert(10 mod 2 = 0);
  Assert(10 mod 3 = 1);
  Assert(10 mod 4 = 2);
  Assert(10 mod 10 = 0);
  Assert(10 mod 11 = 10);
end;

overlay procedure TestComplex;
begin
  WriteLn('--- TestComplex ---');

  Assert(4 - 4 - 4 = -4);
  Assert(10 div 2 * 5 = 25);
  Assert(2 * (3 + 4 * (5 - 6 * (7 + 8 * (9 div 3)))) = -1442);
end;

overlay procedure TestShift;
begin
  WriteLn('--- TestShift ---');

  Assert(1 shl 0 = 1);
  Assert(1 shl 1 = 2);
  Assert(1 shl 8 = 256);
  Assert(1 shl 14 = 16384);
  if SizeOf(Integer) = 2 then
    Assert(1 shl 15 = -32768)
  else
    Assert((1 shl 15) div 2 = 16384);

  Assert(1 shr 0 = 1);
  Assert(2 shr 1 = 1);
  Assert(256 shr 8 = 1);
  Assert(16384 shr 14 = 1);
  if SizeOf(Integer) = 2 then
    Assert(-32768 shr 15 = 1)
  else
    Assert((-32768 shr 15) and 1 = 1);
end;

overlay procedure TestRelOpsUnsigned;
begin
  WriteLn('--- TestRelOpsUnsigned ---');

  Assert(0 = 0);
  Assert(0 <= 0);
  Assert(0 >= 0);

  Assert(1 = 1);
  Assert(1 <= 1);
  Assert(1 >= 1);

  Assert(0 < 1);
  Assert(0 <= 1);
  Assert(0 <> 1);

  Assert(1 > 0);
  Assert(1 >= 0);
  Assert(1 <> 0);

  Assert(not(0 <> 0));
  Assert(not(0 > 0));
  Assert(not(0 < 0));

  Assert(not(1 <> 1));
  Assert(not(1 > 1));
  Assert(not(1 < 1));

  Assert(not(0 >= 1));
  Assert(not(0 > 1));
  Assert(not(0 = 1));

  Assert(not(1 <= 0));
  Assert(not(1 < 0));
  Assert(not(1 = 0));
end;

overlay procedure TestRelOpsSigned;
begin
  WriteLn('--- TestRelOpsSigned ---');

  Assert(-1 = -1);
  Assert(-1 <= -1);
  Assert(-1 >= -1);

  Assert(1 = 1);
  Assert(1 <= 1);
  Assert(1 >= 1);

  Assert(-1 < 1);
  Assert(-1 <= 1);
  Assert(-1 <> 1);

  Assert(1 > -1);
  Assert(1 >= -1);
  Assert(1 <> -1);

  Assert(not(-1 <> -1));
  Assert(not(-1 > -1));
  Assert(not(-1 < -1));

  Assert(not(1 <> 1));
  Assert(not(1 > 1));
  Assert(not(1 < 1));

  Assert(not(-1 >= 1));
  Assert(not(-1 > 1));
  Assert(not(-1 = 1));

  Assert(not(1 <= -1));
  Assert(not(1 < -1));
  Assert(not(1 = -1));
end;

overlay procedure TestRelOpsLarge;
begin
  WriteLn('--- TestRelOpsLarge ---');

  Assert(-23456 = -23456);
  Assert(-23456 <= -23456);
  Assert(-23456 >= -23456);

  Assert(23456 = 23456);
  Assert(23456 <= 23456);
  Assert(23456 >= 23456);

  Assert(-23456 < 23456);
  Assert(-23456 <= 23456);
  Assert(-23456 <> 23456);

  Assert(23456 > -23456);
  Assert(23456 >= -23456);
  Assert(23456 <> -23456);

  Assert(not(-23456 <> -23456));
  Assert(not(-23456 > -23456));
  Assert(not(-23456 < -23456));

  Assert(not(23456 <> 23456));
  Assert(not(23456 > 23456));
  Assert(not(23456 < 23456));

  Assert(not(-23456 >= 23456));
  Assert(not(-23456 > 23456));
  Assert(not(-23456 = 23456));

  Assert(not(23456 <= -23456));
  Assert(not(23456 < -23456));
  Assert(not(23456 = -23456));
end;

overlay procedure TestRelOpsLimits;
begin
  WriteLn('--- TestRelOpsLimits ---');

  Assert(0 < 32767);
  Assert(-32768 < 0);
  Assert(-32768 < 32767);
end;

overlay procedure TestRelOpsBoolean;
begin
  WriteLn('--- TestRelOpsBoolean ---');

  Assert(True = True);
  Assert(True <= True);
  Assert(True >= True);

  Assert(False = False);
  Assert(False <= False);
  Assert(False >= False);

  Assert(True > False);
  Assert(True >= False);
  Assert(True <> False);

  Assert(False < True);
  Assert(False <= True);
  Assert(False <> True);

  Assert(not(True <> True));
  Assert(not(True > True));
  Assert(not(True < True));

  Assert(not(False <> False));
  Assert(not(False > False));
  Assert(not(False < False));

  Assert(not(True <= False));
  Assert(not(True < False));
  Assert(not(True = False));

  Assert(not(False >= True));
  Assert(not(False > True));
  Assert(not(False = True));
end;

overlay procedure TestRelOpsChar;
begin
  WriteLn('--- TestRelOpsChar ---');

  Assert('A' = 'A');
  Assert('A' <= 'A');
  Assert('A' >= 'A');

  Assert('Z' = 'Z');
  Assert('Z' <= 'Z');
  Assert('Z' >= 'Z');

  Assert('A' < 'Z');
  Assert('A' <= 'Z');
  Assert('A' <> 'Z');

  Assert('Z' > 'A');
  Assert('Z' >= 'A');
  Assert('Z' <> 'A');

  Assert(not('A' <> 'A'));
  Assert(not('A' > 'A'));
  Assert(not('A' < 'A'));

  Assert(not('Z' <> 'Z'));
  Assert(not('Z' > 'Z'));
  Assert(not('Z' < 'Z'));

  Assert(not('A' >= 'Z'));
  Assert(not('A' > 'Z'));
  Assert(not('A' = 'Z'));

  Assert(not('Z' <= 'A'));
  Assert(not('Z' < 'A'));
  Assert(not('Z' = 'A'));
end;

overlay procedure TestLogOps;
begin
  WriteLn('--- TestLogOps ---');

  Assert(not(False and False));
  Assert(not(False and True));
  Assert(not(True and False));
  Assert(True and True);

  Assert(not(False or False));
  Assert(False or True);
  Assert(True or False);
  Assert(True or True);

  Assert(not(False xor False));
  Assert(False xor True);
  Assert(True xor False);
  Assert(not(True xor True));

  Assert(not False);
  Assert(True);
end;

overlay procedure TestBitOps;
var
  B1, B2, B3, B4: Byte;
begin
  WriteLn('--- TestBitOps ---');

  Assert(1536 or 768 = 1792);
  Assert(1536 and 768 = 512);
  Assert(1536 xor 768 = 1280);

  Assert(6 or 3 = 7);
  Assert(6 and 3 = 2);
  Assert(6 xor 3 = 5);

  Assert(not 0 = -1);
  Assert(not 1 = -2);
  Assert(not -1 = 0);

  // Regression test for issue #133: and/or/xor operators on Byte-typed
  // expressions must combine the full 16 bit values, not skip the high byte.
  B1 := 17; B2 := 17; B3 := 200; B4 := 200;
  Assert((B1 * B2) and (B3 * B4) = 0);
  if SizeOf(Integer) = 2 then
  begin
    Assert((B1 * B2) or (B3 * B4) = -25247);
    Assert((B1 * B2) xor (B3 * B4) = -25247);
  end
  else
  begin
    Assert(((B1 * B2) or (B3 * B4)) - 20000 = 20289);
    Assert(((B1 * B2) xor (B3 * B4)) - 20000 = 20289);
  end;
end;

overlay procedure TestVarGlobal;
begin
  WriteLn('--- TestVarGlobal ---');

  X := 1;
  Y := 2;
  Z := 3;
  Assert(X = 1);
  Assert(Y = 2);
  Assert(Z = 3);

  X := Y + Z;
  Assert(X = 5);

  X := 0;
  Assert(X = 0);
  X := 32767;
  Assert(X = 32767);
  X := -32768;
  Assert(X = -32768);

  B := True;
  Assert(B);
  B := False;
  Assert(not B);

  C := 'A';
  Assert(C = 'A');
  C := 'Z';
  Assert(C = 'Z');
end;

overlay procedure TestVarLocal;
var
  X, Y, Z: Integer;
  B : Boolean;
  C: Char;
begin
  WriteLn('--- TestVarLocal ---');

  X := 1;
  Y := 2;
  Z := 3;
  Assert(X = 1);
  Assert(Y = 2);
  Assert(Z = 3);

  X := Y + Z;
  Assert(X = 5);

  X := 0;
  Assert(X = 0);
  X := 32767;
  Assert(X = 32767);
  X := -32768;
  Assert(X = -32768);

  B := True;
  Assert(B);
  B := False;
  Assert(not B);

  C := 'A';
  Assert(C = 'A');
  C := 'Z';
  Assert(C = 'Z');
end;

overlay procedure TestVarNested;
var
  X, Y: Integer;
  B : Boolean;
  C: Char;

  procedure Inner;
  var
    X: Integer;
  begin
    X := 42;
    Assert(X = 42);
    Y := 666;
    Assert(Y = 666);
    Z := 4711;
    Assert(Z = 4711);
  end;

begin
  WriteLn('--- TestVarNested ---');

  X := 1;
  Y := 2;
  Z := 3;

  Assert(X = 1);
  Assert(Y = 2);
  Assert(Z = 3);

  Inner;

  Assert(X = 1);
  Assert(Y = 666);
  Assert(Z = 4711);
end;

(* Overlay 1 *)

var
  AbsI: Integer;
  {$ifdef SYS_IR4}
    AbsJ: Integer;
  {$else}
    {$ifdef SYS_AGON}
      AbsJ: Integer absolute $3E;
    {$else}
      {$ifdef SYS_CPM}
        AbsJ: Integer absolute $6C;
      {$else}
        AbsJ: Integer absolute $4000;
      {$endif}
    {$endif}
  {$endif}

  AbsX: Integer absolute AbsI;
  AbsY: Integer absolute AbsJ;
  {$ifdef SYS_IR4}
  AbsZ: Integer absolute '__randseed2';
  {$else}
  AbsZ: Integer absolute '__buffer';
  {$endif}

overlay procedure TestAbsolute;
begin
  WriteLn('--- TestAbsolute ---');

  {$ifndef SYS_IR4}
  {$ifdef SYS_AGON}
    Assert(Addr(AbsJ) = $3E);
  {$else}
    {$ifdef SYS_CPM}
      Assert(Addr(AbsJ) = $6C);
    {$else}
      Assert(Addr(AbsJ) = $4000);
    {$endif}
  {$endif}
  {$endif}

  Assert(Addr(AbsX) = Addr(AbsI));
  Assert(Addr(AbsY) = Addr(AbsJ));
  {$ifdef SYS_IR4}
  AbsZ := 300;
  Assert(AbsZ = 300);
  {$else}
  Assert(Addr(AbsZ) <> 0);
  {$endif}

  AbsI := 100;
  Assert(AbsI = 100);
  Assert(AbsX = 100);
  AbsJ := 200;
  Assert(AbsJ = 200);
  Assert(AbsY = 200);

  AbsX := 101;
  Assert(AbsI = 101);
  Assert(AbsX = 101);
  AbsY := 201;
  Assert(AbsJ = 201);
  Assert(AbsY = 201);
end;

{$ifndef SYS_IR4}
overlay procedure UpperCase(var Strg: Str255);
begin
  inline(
    $dd/$21/$04/$00/    (* ld id,4           *)
    $dd/$39/            (* add ix,sp         *)
    $dd/$6e/0/          (* ld l,[ix+0]       *)
    $dd/$66/1/          (* ld h,[ix+1]       *)
    $46/                (* ld b,(hl)         *)
    $04/                (* inc b             *)
                        (* l1:               *)
    $05/                (* dec b             *)
    $ca/*+20/           (* jp z,l2           *)
    $23/                (* inc hl            *)
    $7e/                (* ld a,(hl)         *)
    $fe/$61/            (* cp 'a'            *)
    $da/*-9/            (* jp c,l1           *)
    $fe/$7b/            (* cp 'z'+1          *)
    $d2/*-14/           (* jp nc,l1          *)
    $d6/$20/            (* sub 20h           *)
    $77/                (* ld (hl),a         *)
    $c3/*-20            (* jp l1             *)
  );                    (* l2:               *)
end;

overlay procedure TestInline;
var
  S: Str255;
begin
  WriteLn('--- TestInline ---');

  S := 'hello, inline world!';
  UpperCase(S);
  Assert(S = 'HELLO, INLINE WORLD!')
end;
{$endif}

const
  Overlay5 = 5;

overlay procedure TestReal;
var
  X, Y, Z: Real;
  I: Integer;
  S: String;

  function Equals(X, Y: Real): Boolean;
  begin
    X := Int(X * 100.0 + 0.5) / 100.0;
    Y := Int(Y * 100.0 + 0.5) / 100.0;
    Equals := X = Y;
  end;

begin
  WriteLn('--- TestReal ---');
  WriteLn;

  WriteLn(' 0.0=', 0.0);
  WriteLn(' 1.0=', 1.0);
  WriteLn('-1.0=', -1.0);
  WriteLn;
  WriteLn('MaxReal=', MaxReal);
  WriteLn;

  Str(MaxReal, S);
  {$ifdef SYS_IR4}
  Assert((Copy(S, 1, 8) = ' 1.70141') and (Copy(S, 13, 4) = 'E+38'));
  {$else}
  Assert(S = ' 1.701411835E+38');
  {$endif}

  Assert(0.0 = 0.0);
  Assert(0.0 <> 1.0);

  Assert(0.0 <= 0.0);
  Assert(0.0 <= 1.0);
  Assert(0.0 < 1.0);

  Assert(1.0 >= 1.0);
  Assert(1.0 >= 0.0);
  Assert(1.0 > 0.0);

  Assert(-1.0 < 1.0);

  Assert(1.0E37 > 1.0E36);
  Assert(-1.0E37 < -1.0E36);

  Assert(4.0 - 4.0 - 4.0 = -4.0);

  X := Pi;
  WriteLn('X=', X);
  {$ifdef SYS_IR4}
  Assert(Abs(X - 3.14159265) < 0.00001);
  {$else}
  Assert(X = 3.14159265359);
  {$endif}

  Y := (1.5 + 0.5) * Pi;
  WriteLn('Y=', Y);
  Assert((Y > 6.28) and (Y < 6.29));

  Z := Pi / 8.0;
  WriteLn('Z=', Z);
  Assert((Z > 0.39) and (Z < 0.40));

  Writeln;
  WriteLn('|        X         |      Sin(X)      |      Cos(X)      |');
  WriteLn('|------------------|------------------|------------------|');

  X := 0.0;
  I := 0;
  while X <= Y + 0.0001 do
  begin
    WriteLn('| ', X, ' | ', Sin(X), ' | ', Cos(X), ' |');
    X := X + Z;
    I := I + 1;
  end;

  Writeln;
  WriteLn('|        X         |      Sin(X)      |      Cos(X)      |');
  WriteLn('|------------------|------------------|------------------|');

  X := 0.0;
  I := 0;
  while X <= Y + 0.0001 do
  begin
    WriteLn('| ', X:16:10, ' | ', Sin(X):16:10, ' | ', Cos(X):16:10, ' |');
    X := X + Z;
    I := I + 1;
  end;

  Assert(X > Y);
  Assert(I = 17);

  Assert(Sin(0.0) = 0.0);
  {$ifdef SYS_IR4}
  Assert(Abs(Sin(Pi / 2.0) - 1.0) < 0.00001);

  Assert(Abs(Cos(0.0) - 1.0) < 0.00001);
  Assert(Abs(Cos(Pi / 2.0)) < 0.00001);
  {$else}
  Assert(Sin(Pi / 2.0) = 1.0);

  Assert(Cos(0.0) = 1.0);
  Assert(Cos(Pi / 2.0) = 0.0);
  {$endif}

  Assert(Tan(0.0) = 0.0);
  Assert(Equals(Tan(Pi / 4.0), Sin(Pi / 4.0) / Cos(Pi / 4.0)));

  Assert(Equals(ArcTan(Tan(Pi / 4.0)), Pi / 4.0));

  Assert(Sqr(4.0) = 16.0);
  Assert(Sqrt(16.0) = 4.0);

  Assert(Abs(10.0) = 10.0);
  Assert(Abs(-10.0) = 10.0);

  Assert(Equals(Exp(1.0), 2.71828182846));
  Assert(Equals(Ln(2.71828182846), 1.0));

  Assert(Equals(Log(10000.0), 4.0));

  Assert(Equals(Frac(Pi), 0.14159));

  WriteLn(Frac(-Pi));

  Assert(Equals(Frac(-Pi), -0.14159));

  Assert(Int(Pi) = 3.0);
  Assert(Int(-Pi) = -3.0);

  Assert(Trunc(Pi) = 3);
  Assert(Trunc(-Pi) = -3);

  Assert(Round(3.7) = 4);
  Assert(Round(-3.7) = -4);

  X := 0.0;
  Y := 0;
  Assert(X = Y);

  WriteLn(Y);

  X := 1.0;
  Y := 1;
  Assert(X = Y);

  WriteLn(Y);

  Assert(1.0 + 1 = 2.0);
  Assert(2 + 1.0 = 3.0);

  Assert(4.0 + - 4.0 = 0.0);
  Assert(4.0 - - 4.0 = 8.0);

  Assert(2.0 * - 4.0 = - 8.0);
  Assert(8.0 / - 4.0 = - 2.0);

  Assert(10.0 / 2.0 * 5.0 = 25.0);

  WriteLn;
end;

overlay procedure TestIncDec;
var
  B: Byte;
  I: Integer;
  C: Char;
  E: (East, North, West, South);
  J: Boolean;
  X: Pointer;
  Y: ^Byte;
  Z: ^Real;
  BigPtr: ^array[0..499] of Char;
begin
  WriteLn('--- TestIncDec ---');

  B := 100;
  Inc(B);
  Assert(B = 101);
  Dec(B);
  Assert(B = 100);

  Inc(B, 155);
  Assert(B = 255);
  Inc(B, 2);
  Assert(B = 1);

  Dec(B, 2);
  Assert(B = 255);
  Dec(B, 155);
  Assert(B = 100);

  I := 255;
  Inc(I);
  Assert(I = 256);
  Dec(I);
  Assert(I = 255);

  Inc(I, 1000);
  Assert(I = 1255);
  Dec(I, 2000);
  Assert(I = -745);

  C := 'X';
  Inc(C);
  Assert(C = 'Y');
  Dec(C);
  Assert(C = 'X');
  Dec(C, 23);
  Assert(C = 'A');
  Inc(C, 25);
  Assert(C = 'Z');

  E := North;
  Inc(E);
  Assert(E = West);
  Dec(E);
  Assert(E = North);

  J := False;
  Inc(J);
  Assert(J = True);
  Dec(J);
  Assert(J = False);

  X := Ptr(1000);
  Y := Ptr(1000);
  Z := Ptr(1000);

  Inc(X);
  Assert(X = Ptr(1001));
  Inc(Y, 3);
  Assert(Y = Ptr(1003));
  Inc(Z);
  {$ifdef SYS_IR4}
  Assert(Z = Ptr(1000 + SizeOf(Real)));
  {$else}
  Assert(Z = Ptr(1006));
  {$endif}

  Dec(X);
  Assert(X = Ptr(1000));
  Dec(Y, 3);
  Assert(Y = Ptr(1000));
  Dec(Z);
  Assert(Z = Ptr(1000));

  BigPtr := Ptr(0);

  Inc(BigPtr, 50);
  Assert(BigPtr = Ptr(25000));
  Dec(BigPtr, 50);
  Assert(BigPtr = Ptr(0))
end;

overlay procedure TestBuiltIns;
var
  S, T: String[15];
  P, Q: Pointer;

  function GetP: Pointer;
  begin
    GetP := P;
  end;

begin
  WriteLn('--- TestBuiltIns ---');

  Assert(MaxInt = 32767);

  Assert(Hi($1234) = $12);
  Assert(Lo($1234) = $34);
  Assert(Swap($1234) = $3412);
  Assert(Chr(65) = 'A');

  S := 'Hello, World!';
  Move(S, T, SizeOf(S));
  Assert(T = S);

  Move(S[1], T[8], 5);
  Assert(T = 'Hello, Hello!');

  Move(S[8], T[1], 5);
  Assert(T = 'World, Hello!');

  T := '';
  Move(S, T, 0);
  Assert(Length(T) = 0);

  S := 'ABC';

  FillChar(S[2], 1, 'b');
  Assert(S = 'AbC');

  FillChar(S[3], 1, 99);
  Assert(S = 'Abc');

  FillChar(S[0], 1, True);
  Assert(S = 'A');

  S[0] := #3;
  FillChar(S[1], 3, 'Z');
  Assert(S = 'ZZZ');

  FillChar(S[2], 0, 'X');
  Assert(S = 'ZZZ');

  P := Ptr(Addr(S[1]));
  FillChar(P^, 3, 'P'); (* De-ref generic pointer *)
  Assert(S = 'PPP');

  P := Ptr(Addr(S));
  Q := Ptr(Addr(T));
  Move(P^, Q^, 10);     (* De-ref generic pointer *)
  Assert(T = 'PPP');

  (* Dereferenced function result and expression value as var parameter *)
  S := 'Alrighty!';
  Move(GetP^, Ptr(Addr(T))^, 10);
  Assert(T = 'Alrighty!');
end;

overlay procedure TestRandom;
var
  I, J: Integer;
  R: Real;
begin
  WriteLn('--- TestRandom ---');

  for I := 1 to 10 do
  begin
    J := Random(10);
    Assert(J >= 0);
    Assert(J < 10);

    R := Random;
    Assert(R >= 0);
    Assert(R < 1);
  end;
end;

(* Unary minus used to be rejected outright for subranges ("Invalid type"),
   and not only complemented the low byte. Both now reduce the subrange to
   its base type first, so everything integral is computed in 16 bit. *)
procedure TestUnaryOnSubranges;
begin
  WriteLn('--- TestUnaryOnSubranges ---');

  S := 12;
  I := -S;
  Assert(I = -12);
  I := not S;
  Assert(I = -13);

  W := 300;
  I := -W;
  Assert(I = -300);
  I := not W;
  Assert(I = -301);
end;

(* Inc and Dec used to reject subranges ("Ordinal or pointer type expected").
   They now pick the 8 or 16 bit code path by the size of the variable, which
   is what matters: a subrange carries Integer as its base type but may well
   occupy a single byte. *)
procedure TestIncDecOnSubranges;
begin
  WriteLn('--- TestIncDecOnSubranges ---');

  S := 12;
  Inc(S);
  Assert(S = 13);
  Dec(S);
  Assert(S = 12);
  Inc(S, 5);
  Assert(S = 17);
  Dec(S, 7);
  Assert(S = 10);

  W := 255;
  Inc(W);
  Assert(W = 256);
  Dec(W);
  Assert(W = 255);
  Inc(W, 1000);
  Assert(W = 1255);
  Dec(W, 1255);
  Assert(W = 0);
end;

(* not on a Byte variable used to complement the low byte only, yielding 254
   for B = 1. Turbo Pascal 3 computes this in 16 bit and returns -2; the
   truncation to a byte happens on assignment, not in the expression. *)
procedure TestNotOnByte;
begin
  WriteLn('--- TestNotOnByte ---');

  By := 1;
  Assert(not By = -2);
  By := not By;
  Assert(By = 254);

  By := 0;
  Assert(not By = -1);

  By := 255;
  Assert(not By = -256);
end;

(* A String or Real constant declared as an alias of another constant used to
   fail to compile, because the alias did not get the tag (the address of the
   value) of the original constant. Issue #172. *)
procedure TestConstAliases;
const
  A = 'Hello';  B = A;
  R = 3.5;      T = R;
begin
  WriteLn('--- TestConstAliases ---');

  Assert(B = 'Hello');
  Assert(Length(B) = 5);
  Assert(T = 3.5);
  Assert(T = R);
end;

{$i report.inc}

begin
  {$ifdef SYS_ZXNEXT}
  SetCpuSpeed(3);
  {$endif}

  WriteLn('*** PASTA/80 Test Suite (ops) ***');
  WriteLn;

  TestConst;

  TestAdd;
  TestSubtract;
  TestMultiply;
  TestDivide;
  TestModulus;
  TestComplex;
  TestShift;

  TestRelOpsUnsigned;
  TestRelOpsSigned;
  TestRelOpsLarge;
  TestRelOpsLimits;
  TestRelOpsBoolean;
  TestRelOpsChar;

  TestLogOps;
  TestBitOps;

  TestVarGlobal;
  TestVarLocal;
  TestVarNested;
  TestAbsolute;

  {$ifndef SYS_IR4}
  TestInline;
  {$endif}

  TestReal;
  TestIncDec;
  TestBuiltIns;
  TestRandom;

  TestUnaryOnSubranges;
  TestIncDecOnSubranges;
  TestNotOnByte;
  TestConstAliases;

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
