program TextTests;

{$a+}
{$m 2048}

type
  Color = (Red, Green, Blue);

overlay procedure TestWriteInteger;
begin
  WriteLn('--- TestWriteInteger ---');

  WriteLn;
  WriteLn('Expected output: 0,1,10,100,1000,10000,32767');
  WriteLn('Actual output  : ', 0, ',', 1, ',',  10, ',', 100, ',', 1000, ',', 10000, ',', 32767);
  WriteLn;
  WriteLn('Expected output: 0,-1,-10,-100,-1000,-10000,-32767');
  WriteLn('Actual output  : ', -0, ',', -1, ',', -10, ',', -100, ',', -1000, ',', -10000, ',', -32768);
  WriteLn;
end;

overlay procedure TestWriteBoolean;
begin
  WriteLn('--- TestWriteBoolean ---');

  WriteLn;
  WriteLn('*True* is ', True);   (* TODO: Want double quotes here *)
  WriteLn('*False* is ', False); (* TODO: Want double quotes here *)
  WriteLn;
end;

overlay procedure TestWriteChar;
var
  C: Char;
begin
  WriteLn('--- TestWriteChar ---');

  for C := ' ' to '~' do
  begin
    if Ord(C) mod 16 = 0 then WriteLn;
    Write(C, ' ');
  end;
  WriteLn;
  WriteLn;
end;

overlay procedure TestWriteByte;
var
  B: Byte;
begin
  WriteLn('--- TestWriteByte ---');

  for B := 0 to 255 do
  begin
    if B mod 8 = 0 then WriteLn;
    Write(B, ' ');
  end;
  WriteLn;
  WriteLn;
end;

overlay procedure TestWriteString;
begin
  WriteLn('--- TestWriteString ---');

  WriteLn;
  WriteLn('(No arguments)');
  WriteLn;      (* TODO Want empty arguments here *)
  WriteLn('(Empty string)');
  WriteLn('');
  WriteLn('(Some text)');
  WriteLn('The quick brown fox jumped over the lazy dog');
  WriteLn;
end;

overlay procedure TestWriteEnums;
var
  C: Color;
begin
  WriteLn('--- TestWriteEnums ---');
  WriteLn;
  for C := Red to Blue do
  begin
    WriteLn('The light is ', C, '.');
  end;
  WriteLn;
end;

const Dummy4 = 0;

overlay procedure TestStrings;
type
  TStr255 = string[255];
  TStr31  = string[31];
  TStr15  = string[15];
  TStr0   = string[0];

  TStringArray = array[0..7] of String[31];

var
  MyStr255: TStr255;
  Canary1: Integer;
  MyStr15: TStr15;
  Canary2: Integer;
  MyStr0: TStr0;
  S, T: String;
  I, N: Integer;
  A: TStringArray;

  function ReverseFunc(S: TStr255): TStr255;
  var
    I, L: Integer;
  begin
    ReverseFunc[0] := S[0];
    L := Length(S);
    for I := 1 to L do
      ReverseFunc[I] := S[L - I + 1];
  end;

  procedure ReverseProc(var S: TStr255);
  var
    I, L: Integer;
    C: Char;
  begin
    L := Length(S);
    for I := 1 to L div 2 do
    begin
      C := S[I];
      S[I] := S[L - I + 1];
      S[L - I + 1] := C;
    end;
  end;

  procedure SwapString(var S, T: TStr31);
  var
    U: String[31];
  begin
    U := S;
    S := T;
    T := U;
  end;

  procedure Sort(var A: TStringArray; Count: Integer);
  var
    I, J: Integer;
    T: String;
    Changed: Boolean;
  begin
    for I := Count - 1 downto 1 do
    begin
      Changed := False;
      for J := 0 to I - 1 do
      begin
        if A[J] > A[J + 1] then
        begin
          SwapString(A[J], A[J + 1]);
          Changed := True;
        end;
      end;
      if not Changed then Exit;
    end;
  end;

  // Various regression tests for String[n] with n < 255 used as parameters
  // and return values. Basically, whenever we get "narrower" and the String
  // is longer than the target String would allow, it needs to be shortened.

  function StrLength(S: TStr15): Byte;
  begin
    StrLength := Length(S);
  end;

  function StrClamp1(S: TStr15): String;
  var
    I: Byte;
  begin
    for I := 1 to Length(S) do
      S[I] := UpCase(S[I]);

    StrClamp1 := S;
  end;

  function StrClamp2(S: String): TStr15;
  var
    I: Byte;
  begin
    for I := 1 to Length(S) do
      S[I] := UpCase(S[I]);

    StrClamp2 := S;
  end;

  function StrClamp3(S: TStr15): TStr15;
  var
    I: Byte;
  begin
    for I := 1 to Length(S) do
      S[I] := UpCase(S[I]);

    StrClamp3 := S;
  end;

  function StrClamp4(S: TStr15): TStr15;
  var
    I: Byte;
  begin
    for I := 1 to Length(S) do
      S[I] := UpCase(S[I]);

    StrClamp4 := S;
  end;

  // Stack-balance tests: after calls with TStr15 value params, an Integer
  // sentinel on the stack must be unaffected (catches the 256 vs N+1 bug).

  function StrPassThru(S: TStr15): TStr15;
  begin
    StrPassThru := S;
  end;

  procedure StrVarAndVal(S: TStr15; var R: TStr15);
  begin
    R := S;
  end;

  function StrTwoParams(A, B: TStr15): String;
  begin
    StrTwoParams := A + B;
  end;

begin
  WriteLn('--- TestStrings ---');
  WriteLn;

  Assert(SizeOf(TStr255) = 256);
  Assert(SizeOf(TStr15) = 16);
  Assert(SizeOf(TStr0) = 1);

  Assert(SizeOf(MyStr255) = 256);
  Assert(SizeOf(MyStr15) = 16);
  Assert(SizeOf(MyStr0) = 1);

  MyStr255 := 'Hello, ZX Spectrum Next!';
  Assert(Length(MyStr255) = 24);

  MyStr15 := 'Hello, ZX Spectrum Next!';
  Assert(Length(MyStr15) = 15);

  MyStr0 := 'Hello, ZX Spectrum Next!';
  Assert(Length(MyStr0) = 0);

  S := 'XYZ';
  Assert(Length(S) = 3);
  Assert(Ord(S[0]) = 3);

  Assert('ZX Spectrum' = 'ZX Spectrum');
  Assert('ZX Spectrum' <> 'ZX Spectrum +');

  Assert('ZX Spectrum' < 'ZX Spectrum +');
  Assert('ZX Spectrum' <= 'ZX Spectrum +');
  Assert('ZX Spectrum' <= 'ZX Spectrum');

  Assert('ZX Spectrum 128' > 'ZX Spectrum');
  Assert('ZX Spectrum 128' >= 'ZX Spectrum');
  Assert('ZX Spectrum 128' >= 'ZX Spectrum 128');

  S := 'ZX 80';
  Assert(S[5] = '0');
  S[5] := '1';
  Assert(S = 'ZX 81');

  A[7] := 'ZX Spectrum +';
  A[6] := 'ZX Spectrum 128 +3';
  A[5] := 'ZX Spectrum Next';
  A[4] := 'ZX 81';
  A[3] := 'ZX Spectrum 128';
  A[2] := 'ZX 80';
  A[1] := 'ZX Spectrum';
  A[0] := 'ZX Spectrum 128 +2';

  Assert(A[7] = 'ZX Spectrum +');
  Assert(A[6] = 'ZX Spectrum 128 +3');
  Assert(A[5] = 'ZX Spectrum Next');
  Assert(A[4] = 'ZX 81');
  Assert(A[3] = 'ZX Spectrum 128');
  Assert(A[2] = 'ZX 80');
  Assert(A[1] = 'ZX Spectrum');
  Assert(A[0] = 'ZX Spectrum 128 +2');

  for I := 0 to 7 do
    WriteLn('#', I, ': ', A[I]);

  WriteLn;
  WriteLn('Sorting...');
  WriteLn;

  Sort(A, 8);

  for I := 0 to 7 do
    WriteLn('#', I, ': ', A[I]);

  Assert(A[7] = 'ZX Spectrum Next');
  Assert(A[6] = 'ZX Spectrum 128 +3');
  Assert(A[5] = 'ZX Spectrum 128 +2');
  Assert(A[4] = 'ZX Spectrum 128');
  Assert(A[3] = 'ZX Spectrum +');
  Assert(A[2] = 'ZX Spectrum');
  Assert(A[1] = 'ZX 81');
  Assert(A[0] = 'ZX 80');

  S := 'ZX Spectrum';
  T := ReverseFunc(S);

  Assert(T <> S);
  Assert(T = 'murtcepS XZ');
  Assert(ReverseFunc(T) = S);

  T := S;
  ReverseProc(T);
  Assert(T <> S);
  Assert(T = 'murtcepS XZ');
  ReverseProc(T);
  Assert(T = S);

  Assert(('ZX' + ' Spectrum ' + 'Next') = 'ZX Spectrum Next');

  Assert(Concat('ZX', ' Spectrum') = 'ZX Spectrum');
  Assert(Concat('ZX', ' Spectrum ', 'Next') = 'ZX Spectrum Next');

  Assert(Copy(S, 5, 0) = '');
  Assert(Copy(S, 1, 2) = 'ZX');
  Assert(Copy(S, 4, 10) = 'Spectrum');
  Assert(Copy(S, 1, 255) = 'ZX Spectrum');

  Assert(Pos('Spectrum', 'ZX Spectrum Next') = 4);
  Assert(Pos('Sinclair', 'ZX Spectrum Next') = 0);

  S := 'ZX Next';
  Insert('Spectrum ', S, 4);
  Assert(S = 'ZX Spectrum Next');

  Delete(S, 12, 5);
  Assert(S = 'ZX Spectrum');

  (* Ensure Delete does never move bytes beyond the string's capacity
     down in memory. *)
  MyStr15 := 'ZX Spectrum';
  Canary1 := 12345;
  Canary2 := 23456;
  Delete(MyStr15, 3, 255);
  Assert(MyStr15 = 'ZX');
  Assert(Canary1 = 12345);
  Assert(Canary2 = 23456);

  (* Insert must never push the destination past its declared capacity.
     What exactly gets truncated is deliberately left open here -- these
     only pin down that nothing is written beyond the variable. *)
  MyStr15 := 'ZX Spectrum';
  Canary1 := 12345;
  Canary2 := 23456;
  Insert('Sinclair', MyStr15, 1);
  Assert(Length(MyStr15) = 15);
  Assert(Canary1 = 12345);
  Assert(Canary2 = 23456);

  Assert('Spectru' + 'm' = 'Spectrum');
  Assert('S' + 'pectrum' = 'Spectrum');

  // Regression tests for broken short strings as parameters and return values

  S := 'The quick brown fox jumped over the lazy dog.';

  Assert(StrLength('XYZ') = 3);
  Assert(StrLength(S) = 15);

  Assert(StrClamp1('XYZ') = 'XYZ');
  Assert(StrClamp1(S) = 'THE QUICK BROWN');

  Assert(StrClamp2('XYZ') = 'XYZ');
  Assert(StrClamp2(S) = 'THE QUICK BROWN');

  Assert(StrClamp3('XYZ') = 'XYZ');
  Assert(StrClamp3(S) = 'THE QUICK BROWN');

  Assert(StrClamp4('XYZ') = 'XYZ');
  Assert(StrClamp4(S) = 'THE QUICK BROWN');

  // Stack-balance checks: N must survive each call unchanged.
  // Use MyStr15 (TStr15) as argument to avoid triggering __strclamp,
  // which is tested separately above via StrClamp1..4.

  MyStr15 := 'Hello';
  N := 42;
  Assert(StrPassThru(MyStr15) = 'Hello');
  Assert(N = 42);                          // Stack still balanced after value param

  N := 99;
  StrVarAndVal(MyStr15, MyStr15);
  Assert(MyStr15 = 'Hello');
  Assert(N = 99);                          // Stack still balanced after val+var param

  N := 7;
  Assert(StrTwoParams('Foo', 'Bar') = 'FooBar');
  Assert(N = 7);                           // Stack still balanced after two value params

  Assert(StrPassThru(StrPassThru('Nest')) = 'Nest');  // Nested call
  Assert(N = 7);                           // Stack still sane after nested call

  WriteLn;
end;

overlay procedure TestWriteFormat;

const
  C: Char = 'X';

  procedure TestWriteDefault;
  begin
    Writeln('Now testing default format...');
    WriteLn;

    WriteLn('|', 0, '|');
    WriteLn('|', 1, '|');
    WriteLn('|', -1, '|');
    WriteLn('|', 1234, '|');
    WriteLn('|', -1234, '|');
    WriteLn('|', 12345, '|');
    WriteLn('|', -12345, '|');

    Writeln;

    WriteLn('|', C, '|');

    Writeln;

    WriteLn('|', False, '|');
    WriteLn('|', True, '|');
    WriteLn('|', Red, '|');
    WriteLn('|', Green, '|');
    WriteLn('|', Blue, '|');

    Writeln;

    WriteLn('|', '', '|');
    WriteLn('|', 'ZX', '|');
    WriteLn('|', 'Spectrum', '|');

    Writeln;

    WriteLn('|', 1.0, '|');
    WriteLn('|', 0.0, '|');
    WriteLn('|', -1.0, '|');
    WriteLn('|', 1234.5678, '|');
    WriteLn('|', -1234.5678, '|');

    WriteLn;
  end;

  procedure TestWriteFormat1(Width: Integer);
  begin
    Writeln('Now testing :', Width, ' format...');
    WriteLn;

    WriteLn('|', 0:Width, '|');
    WriteLn('|', 1:Width, '|');
    WriteLn('|', -1:Width, '|');
    WriteLn('|', 1234:Width, '|');
    WriteLn('|', -1234:Width, '|');
    WriteLn('|', 12345:Width, '|');
    WriteLn('|', -12345:Width, '|');

    Writeln;

    WriteLn('|', C:Width, '|');

    Writeln;

    WriteLn('|', False:Width, '|');
    WriteLn('|', True:Width, '|');
    WriteLn('|', Red:Width, '|');
    WriteLn('|', Green:Width, '|');
    WriteLn('|', Blue:Width, '|');

    Writeln;

    WriteLn('|', '':Width, '|');
    WriteLn('|', 'ZX':Width, '|');
    WriteLn('|', 'Spectrum':Width, '|');

    Writeln;

    WriteLn('|', 1.0:Width, '|');
    WriteLn('|', 0.0:Width, '|');
    WriteLn('|', -1.0:Width, '|');
    WriteLn('|', 1234.5678:Width, '|');
    WriteLn('|', -1234.5678:Width, '|');

    WriteLn;
  end;

  procedure TestWriteFormat2(Width: Integer; Decimals: Integer);
  begin
    Writeln('Now testing :', Width, ':', Decimals, ' format...');
    WriteLn;

    WriteLn('|', 1.0:Width:Decimals, '|');
    WriteLn('|', 0.0:Width:Decimals, '|');
    WriteLn('|', -1.0:Width:Decimals, '|');
    WriteLn('|', 1234.5678:Width:Decimals, '|');
    WriteLn('|', -1234.5678:Width:Decimals, '|');

    WriteLn;
  end;

begin
  Writeln('--- TestWriteFormat ---');
  WriteLn;

  TestWriteDefault;

  TestWriteFormat1(0);
  TestWriteFormat1(5);
  TestWriteFormat1(10);
  TestWriteFormat1(20);

  TestWriteFormat2(0, 0);
  TestWriteFormat2(0, 5);
  TestWriteFormat2(0, 10);
  TestWriteFormat2(5, 5);
  TestWriteFormat2(10, 5);
  TestWriteFormat2(20, 5);
end;

overlay procedure TestStr;
var
  S: String[31];
  C: Color;
  Src: String;
begin
  WriteLn('--- TestStr ---');

  Src := 'Hi';

  { Integer }
  Str(0, S);        Assert(S = '0');
  Str(1, S);        Assert(S = '1');
  Str(-1, S);       Assert(S = '-1');
  Str(32767, S);    Assert(S = '32767');
  Str(-32768, S);   Assert(S = '-32768');

  { Integer with width }
  Str(42:0, S);     Assert(S = '42');
  Str(42:5, S);     Assert(S = '   42');
  Str(-42:5, S);    Assert(S = '  -42');
  Str(42:1, S);     Assert(S = '42');

  { Char }
  Str('A', S);      Assert(S = 'A');
  Str('Z', S);      Assert(S = 'Z');

  { Char with width }
  Str('A':0, S);    Assert(S = 'A');
  Str('A':1, S);    Assert(S = 'A');
  Str('A':5, S);    Assert(S = '    A');

  { String }
  Str(Src, S);      Assert(S = 'Hi');
  Str('Hi', S);     Assert(S = 'Hi');

  { String with width. A width below the length must not truncate, and one
    above the destination's capacity must clamp to it. }
  Str(Src:0, S);    Assert(S = 'Hi');
  Str(Src:1, S);    Assert(S = 'Hi');
  Str(Src:5, S);    Assert(S = '   Hi');
  Str('Hi':5, S);   Assert(S = '   Hi');
  Str(Src:40, S);   Assert(Length(S) = 31);

  { Real - default format }
  Str(0.0, S);      Assert(S = ' 0.000000000E+00');
  Str(1.0, S);      Assert(S = ' 1.000000000E+00');
  Str(-1.0, S);     Assert(S = '-1.000000000E+00');
  Str(100.0, S);    Assert(S = ' 1.000000000E+02');

  { Real with width (scientific) - width is ignored for scientific format }
  Str(1.0:0, S);    Assert(S = ' 1.0E+00');
  Str(1.0:8, S);    Assert(S = ' 1.0E+00');

  { Real with width and decimals (fixed) }
  Str(0.0:0:2, S);      Assert(S = '0.00');
  Str(1.0:0:2, S);      Assert(S = '1.00');
  Str(-1.0:0:2, S);     Assert(S = '-1.00');
  Str(3.14159:0:2, S);  Assert(S = '3.14');
  Str(3.14159:8:2, S);  Assert(S = '    3.14');

  { Regression test for #142: A negative Real that rounds to a
    displayed zero must keep its sign (Turbo Pascal 3+ behavior). }
  Str(-0.00004:8:3, S); Assert(S = '  -0.000');

  { Enum }
  for C := Red to Blue do
  begin
    Str(C, S);
    case C of
      Red:   Assert(S = 'Red');
      Green: Assert(S = 'Green');
      Blue:  Assert(S = 'Blue');
    end;
  end;

  { Enum with width }
  Str(Red:6, S);    Assert(S = '   Red');
  Str(Green:6, S);  Assert(S = ' Green');
  Str(Blue:6, S);   Assert(S = '  Blue');
end;

overlay procedure TestVal;

  type
    TColor = (Red, Yellow, Green, None);

  var
    I: Integer;
    R: Real;
    C: TColor;

  procedure ValInt(S: String; ExpectVal, ExpectErr: Integer);
  var
    V, E: Integer;
  begin
    V := -1234;
    E := -5678;

    Val(S, V, E);

    WriteLn('''', S, ''' -> ', V, ', ', E, ' [Expected ', ExpectVal, ', ', ExpectErr, ']');

    Assert(V = ExpectVal);
    Assert(E = ExpectErr)
  end;

  procedure ValReal(S: String; ExpectVal: Real; ExpectErr: Integer);
  var
    V: Real;
    E: Integer;
  begin
    V := -1234.0;
    E := -5678;

    Val(S, V, E);

    WriteLn('''', S, ''' -> ', V, ', ', E, ' [Expected ', ExpectVal, ', ', ExpectErr, ']');

    Assert(V = ExpectVal);
    Assert(E = ExpectErr)
  end;

  procedure ValEnum(S: String; ExpectVal: TColor; ExpectErr: Integer);
  var
    V: TColor;
    E: Integer;
  begin
    V := None;
    E := -1;

    Val(S, V, E);

    WriteLn('''', S, ''' -> ', V, ', ', E, ' [Expected ', ExpectVal, ', ', ExpectErr, ']');

    Assert(V = ExpectVal);
    Assert(E = ExpectErr)
  end;

begin
  WriteLn('--- TestVal ---');

  ValInt('100', 100, 0);
  ValInt('+100', 100, 0);
  ValInt('-100', -100, 0);
  ValInt('42X', -1234, 3);
  ValInt('X42', -1234, 1);
  ValInt('', -1234, 1);
  ValInt('-', -1234, 2);
  ValInt('+', -1234, 2);

  { Anything past 31 characters is rejected outright: no number, Real or
    identifier needs more, and the limit is what lets the converters write
    a terminator behind the text without asking who owns the memory. The
    reported position is the first one beyond what is accepted. }
  ValInt('1111111111111111111111111111111111111111', -1234, 32);

  ValReal('100', 100.0, 0);
  ValReal('+100', 100.0, 0);
  ValReal('-100', -100.0, 0);
  ValReal('100.', 100.0, 0);
  ValReal('100.0', 100.0, 0);
  ValReal('+100.0', 100.0, 0);
  ValReal('-100.0', -100.0, 0);

  ValReal('2.0E02', 200.0, 0);
  ValReal('+2.0E02', 200.0, 0);
  ValReal('-2.0E02', -200.0, 0);

  ValReal('2.0E+02', 200.0, 0);
  ValReal('2.0E-02', 0.02, 0);

  ValReal('3.0e03', 3000, 0);
  ValReal('3.0E3', 3000, 0);

  ValReal('1.234E02A', -1234.0, 9);
  ValReal('X42.0', -1234.0, 1);
  ValReal('', -1234.0, 1);
  ValReal('-', -1234.0, 2);
  ValReal('+', -1234.0, 2);
  ValReal('4.0E', -1234.0, 5);
  ValReal('4.0E+', -1234.0, 6);
  ValReal('4.0E-', -1234.0, 6);

  ValEnum('Red', Red, 0);
  ValEnum('Yellow', Yellow, 0);
  ValEnum('Green', Green, 0);
(*
  ValEnum('red', Red, 0);
  ValEnum('yellow', Yellow, 0);
  ValEnum('green', Green, 0);
  ValEnum('RED', Red, 0);
  ValEnum('YELLOW', Yellow, 0);
  ValEnum('GREEN', Green, 0);
*)
  ValEnum('blue', None, 1);
  ValEnum('Reddish', None, 1);
  ValEnum('', None, 1);

  { The two-argument form has no error variable and stops the program on bad
    input, so only the succeeding side can be checked here -- the other one
    is tests/errors/valfmt.pas. }
  I := -1234;
  Val('123', I);
  Assert(I = 123);

  R := -1234.0;
  Val('2.5', R);
  Assert((R > 2.4) and (R < 2.6));

  C := None;
  Val('Green', C);
  Assert(C = Green);
end;

(**
 * Regression tests for that ugly Turbo-Pascal-3.0-style '^' control
 * character notation (issue #83). Covers all four places where '^X'
 * can occur:
 *
 * 1. Untyped constants           (ParseConst)
 * 2. Typed String constants      (ParseConstValue, scStringType)
 * 3. Typed Char array constants  (ParseConstValue, array of Char)
 * 4. General expressions         (ParseFactor)
 *
 * In each case '^X' may also appear fused with adjacent string
 * literals, e.g. 'AB'^A'CD'.
 *)
overlay procedure TestCtrlChars;
const
  (* 1. Untyped constants *)
  CtrlA    = ^A;
  CtrlLA   = ^a;
  CtrlZ    = ^Z;
  CtrlLZ   = ^z;
  CtrlAt   = ^@;
  CtrlLB   = ^[;
  CtrlRB   = ^];
  CtrlQ    = ^?;

  CtrlConstStr = ^A^a^Z^z^@^[^]^?;

  (* 2. Typed String constants *)
  TypedStr:  String[12] = ^A^a^Z^z^@^[^]^?;
  MixedStr:  String[12] = 'AB'^A'CD'^[^]'EF';

  (* 3. Typed Char array constants *)
  CharArr: array[0..7] of Char = ^A^a^Z^z^@^[^]^?;

var
  I: Integer;
  S: String[12];
  Ch: Char;

begin
  WriteLn('--- TestCtrl ---');

  (* 1. Untyped constants *)
  Assert(Ord(CtrlA)  = 1);
  Assert(Ord(CtrlLA) = 1);
  Assert(Ord(CtrlZ)  = 26);
  Assert(Ord(CtrlLZ) = 26);
  Assert(Ord(CtrlAt) = 0);
  Assert(Ord(CtrlLB) = 27);
  Assert(Ord(CtrlRB) = 29);
  Assert(Ord(CtrlQ)  = 127);

  Assert(Length(CtrlConstStr) = 8);
  Assert(CtrlConstStr = Chr(1) + Chr(1) + Chr(26) + Chr(26) + Chr(0) +
                         Chr(27) + Chr(29) + Chr(127));

  (* 2. Typed String constants *)
  Assert(Length(TypedStr) = 8);
  Assert(TypedStr = CtrlConstStr);

  Assert(Length(MixedStr) = 9);
  Assert(MixedStr = 'AB' + Chr(1) + 'CD' + Chr(27) + Chr(29) + 'EF');

  (* 3. Typed Char array constants *)
  for I := 0 to 7 do
    Assert(Ord(CharArr[I]) = Ord(TypedStr[I + 1]));

  (* 4. General expressions *)
  Ch := ^A;
  Assert(Ord(Ch) = 1);
  Assert(Ord(^?) = 127);

  S := 'Hello'^A'World';
  Assert(Length(S) = 11);
  Assert(S = 'Hello' + Chr(1) + 'World');

  S := 'ABC'^[^]'DEF';
  Assert(S = 'ABC' + Chr(27) + Chr(29) + 'DEF');
end;

{$i report.inc}

begin
  {$ifdef SYS_ZXNEXT}
  SetCpuSpeed(3);
  {$endif}

  WriteLn('*** PASTA/80 Test Suite (text) ***');
  WriteLn;

  TestStrings;
  TestCtrlChars;

  TestWriteInteger;
  TestWriteBoolean;
  TestWriteChar;
  TestWriteByte;
  TestWriteString;
  TestWriteEnums;
  TestWriteFormat;

  TestStr;
  TestVal;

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
