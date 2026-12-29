program Types;

{$a+}
{$m 2048}

const
  Start = 10;
  Stop  = 20;
  NegLo = -100;

type
  Color = (Red, Green, Blue);

  TIntArray100 = array[0..99] of Integer;

  TPoint = record
    X, Y: Integer;
  end;

  TPointOptSemi = record
    X, Y: Integer
  end;

  SubRange1 = 10 .. 20;
  SubRange2 = Start .. 20;
  SubRange3 = 10 .. Stop;
  SubRange4 = Start .. Stop;

  ColorRange = Red .. Green;

  ArrayWithConstants = array[Start..Stop] of Byte;

  StringWithConst = String[Stop];

  Small  = 10 .. 20;     { one byte wide }
  Wide   = 0 .. 30000;   { two bytes wide }
  Letter = 'a' .. 'z';   { one byte wide }
  Signed = NegLo .. 100; { needs two bytes because of the lower bound }

var
  X: Integer;
  B: Boolean;
  C: Char;

  BeforeA: Integer;
  GlobalIntArray: TIntArray100;
  AfterA: Integer;

  AA: array[0..9] of array[0..9] of Integer;

  CA: array[0..2] of Color;

  Guard1: Integer;
  S:      Small;         { deliberately framed by the guards }
  Guard2: Integer;
  W:      Wide;
  Ch:     Letter;
  Neg:    Signed;
  I:      Integer;

const Dummy1 = 0;

overlay procedure TestArrays;
const
  Jan = 1;
  Dec = 12;
  DaysInMonth: array[Jan..Dec] of Integer = (
    31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31
  );
var
  RgbLed: array[Color] of Byte;
  IsPrime: array[2..20] of Boolean;
  UpperCase: array['a'..'z'] of Char;
  I: Integer;
  B: TIntArray100;
  C: Char;
  S: String[255];
  AndGate: array[Boolean] of array[Boolean] of Boolean;
  OrGate: array[Boolean, Boolean] of Boolean;
  P, Q: Boolean;
begin
  WriteLn('--- TestArrays ---');

  BeforeA := 32767;

  for I := 0 to 99 do
    GlobalIntArray[I] := I * I;

  AfterA := 32767;

  Assert(BeforeA = 32767);

  for I := 0 to 99 do
    Assert(GlobalIntArray[I] = I * I);

  Assert(AfterA = 32767);

  B := GlobalIntArray;

  for I := 0 to 99 do
    Assert(B[I] = GlobalIntArray[I]);

  for I := 0 to 99 do
    B[I] := B[I] + 1;

  for I := 0 to 99 do
    Assert(B[I] = GlobalIntArray[I] + 1);

  (* Ugly alternative syntax works, too (although not perfectly) *)
  B(. 42 .) := 1000;
  Assert(B(. 42 .) = 1000);

  WriteLn('Color: ', Low(Color), '..', High(Color));
  WriteLn('RgbLed: ', Low(RgbLed), '..', High(RgbLed));
  WriteLn('IsPrime: ', Low(IsPrime), '..', High(IsPrime));

  Assert(Low(Color) = Red);
  Assert(High(Color) = Blue);
  Assert(Low(RgbLed) = Red);
  Assert(High(RgbLed) = Blue);
  Assert(Low(IsPrime) = 2);
  Assert(High(IsPrime) = 20);

  WriteLn;

  WriteLn('DaysInMonth: ', Low(DaysInMonth), '..', High(DaysInMonth));

  WriteLn;

  Assert(Low(DaysInMonth) = Jan);
  Assert(High(DaysInMonth) = Dec);

  for I := Jan to Dec do
    WriteLn('Month ', I, ' has ', DaysInMonth[I], ' days.');

  WriteLn;

  WriteLn('ToUpper: ', Low(UpperCase), '..', High(UpperCase));
  WriteLn;

  Assert(Low(UpperCase) = 'a');
  Assert(High(UpperCase) = 'z');

  for C := Low(UpperCase) to High(UpperCase) do
    UpperCase[C] := Char(Ord(C) - 32);

  S := 'The quick brown fox jumped over the lazy dog.';

  for I := 1 to Length(S) do
  begin
    C := S[I];
    if (C >= 'a') and (C <= 'z') then S[I] := UpperCase[C];
  end;

  WriteLn(S);

  Assert(S = 'THE QUICK BROWN FOX JUMPED OVER THE LAZY DOG.');

  AndGate[False][False] := False;
  AndGate[False][True] := False;
  AndGate[True, False] := False;
  AndGate[True, True] := True;

  OrGate[False][False] := False;
  OrGate[False][True] := True;
  OrGate[True, False] := True;
  OrGate[True, True] := True;

  for P := False to True do
    for Q := False to True do
    begin
      Assert(AndGate[P, Q] = P and Q);
      Assert(OrGate[P, Q] = P or Q);
    end;

  Assert(Low(AndGate) = False);
  Assert(High(AndGate) = True);
  Assert(Low(AndGate[False]) = False);
  Assert(High(AndGate[False]) = True);
  Assert(SizeOf(AndGate) = 4);
  Assert(SizeOf(AndGate[False]) = 2);

  Assert(Low(OrGate) = False);
  Assert(High(OrGate) = True);
  Assert(Low(OrGate[False]) = False);
  Assert(High(OrGate[False]) = True);
  Assert(SizeOf(OrGate) = 4);
  Assert(SizeOf(OrGate[False]) = 2);
end;

overlay procedure TestHighLow;
begin
  WriteLn('--- TestHighLow ---');

  Assert(Low(Integer) = -32768);
  Assert(High(Integer) = 32767);

  Assert(Low(Byte) = 0);
  Assert(High(Byte) = 255);

  Assert(Low(Char) = #0);
  Assert(High(Char) = #255);

  Assert(Low(Boolean) = False);
  Assert(High(Boolean) = True);
end;

overlay procedure SwapPointProc(var P: TPoint);
var
  I: Integer;
begin
  I := P.X;
  P.X := P.Y;
  P.Y := I;
end;

overlay function SwapPointFunc(P: TPoint): TPoint;
begin
  SwapPointFunc.X := P.Y;
  SwapPointFunc.Y := P.X;
end;

overlay procedure TestRecords;
var
  P, Q: TPoint;
begin
  WriteLn('--- TestRecords ---');

  P.X := 100;
  P.Y := 200;

  Assert(P.X = 100);
  Assert(P.Y = 200);

  Q := P;

  P.X := 0;
  P.Y := 0;

  Assert(Q.X = 100);
  Assert(Q.Y = 200);

  P := Q;

  Assert(P.X = 100);
  Assert(P.Y = 200);

  SwapPointProc(P);

  Assert(P.X = 200);
  Assert(P.Y = 100);

  Q := SwapPointFunc(P);

  Assert(Q.X = 100);
  Assert(Q.Y = 200);
end;

overlay procedure TestVariantRecords;
type
  Rec1 = record
    C: Char;
    case Boolean of
      False: (I: Integer;);
      True:  (Lo, Hi: Byte;);
  end;

  Rec2 = record
    C: Char;
    case B: Boolean of
      False: (I: Integer;);
      True:  (Lo, Hi: Byte;);
  end;

  Rec3 = record
    case Code: Integer of
      0: ( B: Boolean; );
      1: ( C: Char;    );
      2: ( Y: Byte;    );
      3: ( I: Integer; );
      4: ( R: Real;    );
      5: ( S: record
                case Boolean of
                  False: ( Text: String; );
                  True:  ( Len: Byte; Chrs: array[1..255] of Char; );
              end;
         );
  end;

  Rec4 = record
    X : Integer;
    case Byte of
      2 : ( Y : Integer;
            case Byte of
              3 : ( Z : Integer; );
              4:  ( P : Char; );
          );
      5: ( Q: Char; );
  end;

var
  R1: Rec1;
  R2: Rec2;

const
  R2a: Rec2 = (
    C: 'A';
    B: False;
    I: 42;
  );

  R2b: Rec2 = (
    C: 'B';
    B: True;
    Lo: 1;
    Hi: 2;
  );

  R2c: Rec2 = (
    B: True;
    Lo: 1;
    Hi: 2;
  );

  R2d: Rec2 = (
    C: 'D';
    Hi: 2;
  );

  R2e: Rec2 = (
    C: 'E';
  );

  R2f: Rec2 = (
  );

  R2g: Rec2 = (
    ;;;;;;;;;
  );

var
  R4: Rec4;
  A, IntSz: Integer;
  IsLE: Boolean;

begin
  WriteLn('--- TestVariantRecords ---');

  IntSz := SizeOf(Integer);
  R1.I := 1;
  IsLE := R1.Lo = 1;

  A := Addr(R1);
  Assert(Addr(R1.C) = A);
  Assert(Addr(R1.I) = A + 1);
  Assert(Addr(R1.Lo) = A + 1);
  Assert(Addr(R1.Hi) = A + 2);
  Assert(SizeOf(R1) = 1 + IntSz);

  A := Addr(R2);
  Assert(Addr(R2.C) = A);
  Assert(Addr(R2.B) = A + 1);
  Assert(Addr(R2.I) = A + 2);
  Assert(Addr(R2.Lo) = A + 2);
  Assert(Addr(R2.Hi) = A + 3);
  Assert(SizeOf(R2) = 2 + IntSz);

  R2.C := 'X';
  R2.B := False;
  R2.I := 16383;

  Assert(R2.C = 'X');
  Assert(not R2.B);
  Assert(R2.I = 16383);
  if IsLE then
  begin
    Assert(R2.Lo = 255);
    Assert(R2.Hi = 63);
  end
  else if IntSz = 2 then
  begin
    Assert(R2.Lo = 63);
    Assert(R2.Hi = 255);
  end
  else
  begin
    Assert(R2.Lo = 0);
    Assert(R2.Hi = 0);
  end;

  R2.B := True;
  R2.Hi := 64;
  R2.Lo := 0;

  Assert(R2.B);
  if IsLE then
    Assert(R2.I = 16384)
  else
    Assert((R2.I shr ((IntSz - 2) * 8)) = 64);
  Assert(R2.Lo = 0);
  Assert(R2.Hi = 64);

  Assert(R2a.C = 'A');
  Assert(not R2a.B);
  Assert(R2a.I = 42);

  Assert(R2b.C = 'B');
  Assert(R2b.B);
  if IsLE then
    Assert(R2b.I = 513)
  else
    Assert((R2b.I shr ((IntSz - 2) * 8)) = 258);

  Assert(R2c.B);
  if IsLE then
    Assert(R2c.I = 513)
  else
    Assert((R2c.I shr ((IntSz - 2) * 8)) = 258);

  Assert(R2d.C = 'D');
  Assert(R2d.Hi = 2);

  Assert(R2e.C = 'E');

  A := Addr(R4);
  Assert(Addr(R4.X) = A);
  Assert(Addr(R4.Y) = A + IntSz);
  Assert(Addr(R4.Z) = A + 2 * IntSz);
  Assert(Addr(R4.P) = A + 2 * IntSz);
  Assert(Addr(R4.Q) = A + IntSz);
  Assert(SizeOf(R4) = 3 * IntSz);
end;

overlay procedure TestSets;
type
  Day = (Mon, Tue, Wed, Thu, Fri, Sat, Sun);

  DaySet = set of Day;

  String5 = String[255];

  CharSet = set of Char;

const
  AllDays: DaySet = [Mon..Sun];
  Working: DaySet = [Mon..Fri];
  Weekend: DaySet = [Sat, Sun];
  Mon_Thu: DaySet = [Mon..Thu];
  Thu_Sun: DaySet = [Thu..Sun];

var
  Lower, Upper, Digit, Alpha, CS: set of Char;

  Primes: set of Byte;

  I: Byte;

  C, X, Y, Z: Char;

  procedure DumpSet(DS: DaySet);
  var
    D: Day;
    First: Boolean;
  begin
    Write('[');
    First := True;
    for D := Mon to Sun do
    begin
      if D in DS then
      begin
        if First then First := False else Write(',');
        Write(D);
      end;
    end;
    WriteLn(']');
  end;

  function SetToStr(CS: CharSet): String;
  var
    S: String;
    C: Char;
  begin
    S := '';

    for C := ' ' to Chr(255) do
      if C in CS then S := S + C;

    SetToStr := S;
  end;

  function Check(B: Boolean): String5;
  begin
    if B then Check := '  X  ' else Check := '     ';
  end;

begin
  WriteLn('--- TestSets ---');
  WriteLn;

  Write('AllDays .............. '); DumpSet(AllDays);
  Write('Working .............. '); DumpSet(Working);
  Write('Weekend .............. '); DumpSet(Weekend);

  WriteLn;

  WriteLn('Fri in Weekend ....... ', Fri in Weekend);
  WriteLn('Sat in Weekend ....... ', Sat in Weekend);

  Assert(not (Fri in Weekend));
  Assert(Sat in Weekend);

  WriteLn;

  Write('Working + Weekend .... '); DumpSet(Working + Weekend);
  Write('AllDays - Weekend .... '); DumpSet(AllDays - Weekend);
  Write('Mon_Thu * Thu_Sun .... '); DumpSet(Mon_Thu * Thu_Sun);

  Assert(Working + Weekend = AllDays);
  Assert(AllDays - Weekend = Working);
  Assert(Mon_Thu * Thu_Sun = [Thu]);

  WriteLn;

  WriteLn('Weekend = Weekend .... ', Weekend = Weekend);
  WriteLn('Weekend <> Weekend ... ', Weekend <> Weekend);
  WriteLn('Working <= AllDays ... ', Working <= AllDays);
  WriteLn('Working >= AllDays ... ', Working >= AllDays);
  WriteLn('Weekend <= Weekend ... ', Weekend <= Weekend);
  WriteLn('Weekend >= Weekend ... ', Weekend >= Weekend);

  Assert(Weekend = Weekend);
  Assert(not (Weekend <> Weekend));
  Assert(Working <= AllDays);
  Assert(not(Working >= AllDays));
  Assert(Weekend <= Weekend);
  Assert(Weekend >= Weekend);


  Lower := ['a'..'z'];
  Upper := ['A'..'Z'];
  Digit := ['0'..'9'];
  Alpha := Lower + Upper + Digit;

  WriteLn;

  WriteLn('Chr Lower Upper Digit Alpha');
  WriteLn('''m'' ', Check('m' in Lower), ' ', Check('m' in Upper), ' ',
                   Check('m' in Digit), ' ', Check('m' in Alpha));
  WriteLn('''M'' ', Check('M' in Lower), ' ', Check('M' in Upper), ' ',
                   Check('M' in Digit), ' ', Check('M' in Alpha));
  WriteLn('''5'' ', Check('5' in Lower), ' ', Check('5' in Upper), ' ',
                   Check('5' in Digit), ' ', Check('5' in Alpha));

  Assert('m' in Lower);
  Assert('M' in Upper);
  Assert('5' in Digit);

  WriteLn;

  Primes := [2, 3, 5, 7, 11, 13, 17, 23, 29, 31];
  Write('Some primes: ');
  for I := 0 to 31 do
    if I in Primes then
      Write(I, ' ');
  WriteLn;

  Assert(11 in Primes);
  Assert(not (12 in Primes));
  Assert(13 in Primes);

  Include(Primes, 42);
  Assert(42 in Primes);
  Exclude(Primes, 42);
  Assert(not (42 in Primes));

  CS := [];

  Assert(SetToStr(CS) = '');

  CS := ['a', 'b', 'c', 'x'..'z'];

  Assert(SetToStr(CS) = 'abcxyz');

  C := 'c';
  X := 'x';
  Y := 'y';
  Z := 'z';

  CS := ['a', 'b', C, X .. Z];
  Assert(SetToStr(CS) = 'abcxyz');

  CS := ['a', 'b', C, Y .. Y];
  Assert(SetToStr(CS) = 'abcy');

  CS := ['a', 'b', C, Z .. X];
  Assert(SetToStr(CS) = 'abc');

  WriteLn;
end;

overlay procedure TestArraysOfArrays;
var
  I, J: Integer;
begin
  WriteLn('--- TestArraysOfArrays ---');

  for I := 0 to 9 do
    for J := 0 to 9 do
      AA[I][J] := 10 * I + J;

  for I := 0 to 9 do
    for J := 0 to 9 do
      Assert(AA[I][J] = 10 * I + J);
end;

overlay procedure TestTypeChecks;
var
  I: Integer;
  B: Byte;
  A: array[0..4] of Byte;

  procedure Local(Expected: Integer; Actual: Byte);
  begin
    Assert(Expected = Actual);
  end;

begin
  WriteLn('--- TestTypeChecks ---');

  B := 255;
  Assert(B = 255);

  B := 513;
  Assert(B = 1);

  I := 255;
  Assert(I = 255);

  I := 513;
  Assert(I = 513);

  I := 255;
  B := I;
  I := B;
  Assert(B = 255);
  Assert(I = 255);

  I := 513;
  B := I;
  I := B;
  Assert(B = 1);
  Assert(I = 1);

  for I := 0 to 4 do
    A[I] := 10 * I;

  for I := 0 to 4 do
    Assert(A[I] = 10 * I);

  for I := 0 to 4 do
    A[I] := 1024 + 10 * I;

  for I := 0 to 4 do
    Assert(A[I] = 10 * I);

  Local(255, 255);
  Local(1, 513);
end;

overlay procedure TestEnums;
var
  C: Color;
  I: Integer;
begin
  WriteLn('--- TestEnums ---');
  C := Red;
  Assert(C <> Green);

  C := Green;
  Assert(C = Green);

  C := Green;
  Assert(C > Red);
  Assert(C >= Green);
  Assert(C <= Green);
  Assert(C < Blue);

  Assert(Red = Pred(Green));
  Assert(Succ(Red) = Green);

  Assert(Green = Pred(Blue));
  Assert(Succ(Green) = Blue);

  Assert(Even(Red));
  Assert(Odd(Green));

  Assert(Low(Color) = Red);
  Assert(High(Color) = Blue);

  I := 0;
  for C := Red to Blue do
  begin
    Assert(Ord(C) = I);
    Assert(C = Color(I));
    I := I + 1;
  end;

  CA[0] := Red;
  CA[1] := Green;
  CA[2] := Blue;

  Assert(CA[0] = Red);
  Assert(CA[1] = Green);
  Assert(CA[2] = Blue);

  I := 0;
  for C := Red to Blue do
  begin
    Assert(C = CA[I]);
    I := I + 1;
  end;

  I := 2;
  for C := Blue downto Red do
  begin
    Assert(C = CA[I]);
    I := I - 1;
  end;
end;

overlay procedure TestSizeOf;
begin
  WriteLn('--- TestSizeOf ---');

  Assert((SizeOf(Integer) = 2) or (SizeOf(Integer) = 3) or
         (SizeOf(Integer) = 4) or (SizeOf(Integer) = 8));
  Assert(SizeOf(Boolean) = 1);
  Assert(SizeOf(Char) = 1);

  Assert(SizeOf(Color) = 1);
  Assert(SizeOf(TIntArray100) = 100 * SizeOf(Integer));
  Assert(SizeOf(TPoint) = 2 * SizeOf(Integer));

  Assert(SizeOf(X) = SizeOf(Integer));
  Assert(SizeOf(B) = 1);
  Assert(SizeOf(C) = 1);

  Assert(SizeOf(CA) = 3);

  Assert(SizeOf(GlobalIntArray) = 100 * SizeOf(Integer));
end;

const Dummy3 = 0;

overlay procedure TestSubrange;
var
  V1: SubRange1;
  V2: SubRange2;
  V3: SubRange3;
  V4: SubRange4;
  A:  array[SubRange1] of Integer;
  I:  Integer;
begin
  WriteLn('--- TestSubrange ---');

  (* Low() and High() *)
  Assert(Low(SubRange1)  = 10);
  Assert(High(SubRange1) = 20);
  Assert(Low(SubRange2)  = 10);
  Assert(High(SubRange2) = 20);
  Assert(Low(SubRange3)  = 10);
  Assert(High(SubRange3) = 20);
  Assert(Low(SubRange4)  = 10);
  Assert(High(SubRange4) = 20);

  (* SizeOf() -- bounds of 10..20 fit into a byte, so one byte each. The base
     type is Integer, but the storage is what SizeOf reports (issue #157). *)
  Assert(SizeOf(V1) = 1);
  Assert(SizeOf(V2) = 1);
  Assert(SizeOf(V3) = 1);
  Assert(SizeOf(V4) = 1);

  (* Variable assignment and arithmetic *)
  V1 := 10;
  Assert(V1 = 10);
  V1 := 20;
  Assert(V1 = 20);
  V2 := 15;
  Assert(V2 = 15);
  V3 := V2;
  Assert(V3 = 15);
  V4 := 15;
  Assert(V4 = V3);

  (* Ord, Pred, Succ *)
  V1 := 12;
  Assert(Ord(V1)  = 12);
  Assert(Pred(V1) = 11);
  Assert(Succ(V1) = 13);

  (* Array indexed by subrange type *)
  for I := Low(SubRange1) to High(SubRange1) do
    A[I] := I * 2;
  Assert(A[10] = 20);
  Assert(A[15] = 30);
  Assert(A[20] = 40);

  (* Succ/Pred on enum values *)
  Assert(Succ(Red) = Green);
  Assert(Pred(Green) = Red);

  (* Arithmetic with subrange variables *)
  V1 := 12;
  V2 := 15;
  I := V1 + V2;
  Assert(I = 27);
  I := V2 - V1;
  Assert(I = 3);
  I := V1 * 2;
  Assert(I = 24);
  I := V2 div V1;
  Assert(I = 1);
  I := V2 mod V1;
  Assert(I = 3);

  (* Mixed subrange and integer arithmetic *)
  I := 100;
  I := I + V1;
  Assert(I = 112);
  I := V2 + 5;
  Assert(I = 20);

  (* Enum subrange type *)
  Assert(Low(ColorRange)  = Red);
  Assert(High(ColorRange) = Green);
end;


(* SizeOf used to report the size of the base type, so a byte sized subrange
   claimed to be two bytes wide -- enough for FillChar to run past the end of
   the variable. Issue #157. *)
procedure TestSizeOfSubranges;
begin
  WriteLn('--- TestSizeOfSubranges ---');

  Assert(SizeOf(S) = 1);
  Assert(SizeOf(W) = SizeOf(Integer));
  Assert(SizeOf(Ch) = 1);
  Assert(SizeOf(Neg) = SizeOf(Integer));
end;

(* A subrange was stored in a single byte whenever its upper bound fit into
   one, no matter what the lower bound was, so negative values came back
   zero-extended: -100 read as 156. Issue #158. *)
procedure TestNegativeSubrange;
begin
  WriteLn('--- TestNegativeSubrange ---');

  Neg := -100;
  I := Neg;
  Assert(I = -100);

  Neg := 0;
  I := Neg;
  Assert(I = 0);

  Neg := 100;
  I := Neg;
  Assert(I = 100);
end;

(* Negative literals as bounds, e.g. ARRAY[-1..2], used to be rejected with
   "Expected Identifier, but got -". *)
procedure TestNegativeLiteralBounds;
var
  A: array[-1..2] of Integer;
  N: -5 .. -1;
begin
  WriteLn('--- TestNegativeLiteralBounds ---');

  A[-1] := 7;
  A[2] := 9;
  Assert(A[-1] = 7);
  Assert(A[2] = 9);
  Assert(SizeOf(A) = 4 * SizeOf(Integer));

  N := -5;
  I := N;
  Assert(I = -5);
end;

(* Assigning to a byte sized subrange used to write two bytes and clobber
   whatever followed the variable, because the assignment stored with the type
   TypeCheck returns -- the reduced base type -- instead of the type of the
   target variable. Issue #159. *)
procedure TestStoreWidth;
begin
  WriteLn('--- TestStoreWidth ---');

  Guard1 := 1111;
  Guard2 := 2222;

  S := 15;

  Assert(S = 15);
  Assert(Guard1 = 1111);
  Assert(Guard2 = 2222);
end;

{$i report.inc}

begin
  {$ifdef SYS_ZXNEXT}
  SetCpuSpeed(3);
  {$endif}

  WriteLn('*** PASTA/80 Test Suite (types) ***');
  WriteLn;

  TestArrays;
  TestArraysOfArrays;
  TestHighLow;
  TestRecords;
  TestVariantRecords;
  TestSets;
  TestEnums;
  TestSubrange;
  TestSizeOf;
  TestTypeChecks;

  TestSizeOfSubranges;
  TestNegativeSubrange;
  TestNegativeLiteralBounds;
  TestStoreWidth;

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
