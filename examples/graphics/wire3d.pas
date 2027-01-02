program Wire3D;

{$A+,B-,U-}
{$i graph.pas}
{$i sysutils.pas}

const
  MaxVerts = 85;
  MaxFaces = 77;
  MaxEdges = 160;
  NumModels = 11;
  RotPeriodMs = 6000.0;
  MaxFrameMs = 200.0;

  { Quarter-wave sine table: 0..63 -> 0..128 }
  SinQ: array[0..63] of Byte = (
      0,   3,   6,   9,  13,  16,  19,  22,
     25,  28,  31,  34,  37,  40,  43,  46,
     49,  52,  55,  58,  60,  63,  66,  69,
     71,  74,  76,  79,  81,  84,  86,  89,
     91,  93,  95,  97,  99, 101, 103, 105,
    107, 109, 110, 112, 113, 115, 116, 118,
    119, 120, 121, 122, 123, 124, 125, 125,
    126, 127, 127, 127, 128, 128, 128, 128
  );

var
  VX, VY, VZ: array[1..MaxVerts] of Integer;
  FA, FB, FC: array[1..MaxFaces] of Byte;
  EV0, EV1, EF0, EF1: array[1..MaxEdges] of Byte;
  NumVerts, NumFaces, NumEdges: Integer;
  BgColor, ShipColor: Integer;

  PX, PY: array[1..MaxVerts] of Integer;
  FaceVis: array[1..MaxFaces] of Boolean;
  OldX1, OldY1, OldX2, OldY2: array[1..MaxEdges] of Integer;
  OldVis: array[1..MaxEdges] of Boolean;

  R00, R01, R02, R10, R11, R12, R20, R21, R22: Integer;
  Ax, Ay, Az, CenterX, CenterY, Scale: Integer;

function Sar7(V: Integer): Integer;
begin
  if V < 0 then
    Sar7 := -((-V) shr 7)
  else
    Sar7 := V shr 7;
end;

function ISin(A: Integer): Integer;
begin
  A := A and 255;
  if A < 64 then
    ISin := SinQ[A]
  else if A < 128 then
    ISin := SinQ[127 - A]
  else if A < 192 then
    ISin := -SinQ[A - 128]
  else
    ISin := -SinQ[255 - A];
end;

function ICos(A: Integer): Integer;
begin
  ICos := ISin(A + 64);
end;

{ Base-64 decoder: '0'..'9' -> 0..9, 'a'..'z' -> 10..35, '?'..'Z' -> 36..63 }
function Dec64(C: Char): Integer;
begin
  if C <= '9' then
    Dec64 := Ord(C) - Ord('0')
  else if C <= 'Z' then
    Dec64 := Ord(C) - Ord('?') + 36
  else
    Dec64 := Ord(C) - Ord('a') + 10;
end;

function Dec64Pair(var S: String; I: Integer): Integer;
begin
  Dec64Pair := (Dec64(S[I]) shl 6) or Dec64(S[I + 1]);
end;

{ Decode 2 base-64 chars per component from separate X, Y, Z strings }
procedure AddVerts(XS, YS, ZS: String);
var
  I, N: Integer;
begin
  N := Length(XS);
  I := 1;
  while I + 1 <= N do
  begin
    Inc(NumVerts);
    VX[NumVerts] := Dec64Pair(XS, I) - 2048;
    VY[NumVerts] := Dec64Pair(YS, I) - 2048;
    VZ[NumVerts] := Dec64Pair(ZS, I) - 2048;
    I := I + 2;
  end;
end;

procedure AddEdge(V0, V1, F: Byte);
var
  I: Integer;
  T: Byte;
begin
  if V0 > V1 then
  begin
    T := V0; V0 := V1; V1 := T;
  end;
  for I := 1 to NumEdges do
    if (EV0[I] = V0) and (EV1[I] = V1) then
    begin
      if F = 0 then
      begin
        EF0[I] := 0;
        EF1[I] := 0;
      end
      else if EF0[I] <> 0 then
        EF1[I] := F;
      Exit;
    end;
  Inc(NumEdges);
  EV0[NumEdges] := V0;
  EV1[NumEdges] := V1;
  EF0[NumEdges] := F;
  EF1[NumEdges] := F;
end;

{ Space-separated W-char base-64 tokens: 2*W chars = unculled line, 3*W+ chars = face }
procedure AddPolys(W: Integer; S: String);
var
  I, N, Start, Len, J, K, F: Integer;
  V, First, Prev: Byte;
begin
  N := Length(S);
  I := 1;
  while I <= N do
  begin
    while (I <= N) and (S[I] = ' ') do Inc(I);
    Start := I;
    while (I <= N) and (S[I] <> ' ') do Inc(I);
    Len := I - Start;
    if Len >= W + W then
    begin
      if Len = W + W then
        F := 0
      else
      begin
        Inc(NumFaces);
        F := NumFaces;
      end;
      J := 0;
      K := 0;
      while J < Len do
      begin
        if W = 1 then
          V := Dec64(S[Start + J]) + 1
        else
          V := Dec64Pair(S, Start + J) + 1;
        if K = 0 then
          First := V
        else
          AddEdge(Prev, V, F);
        if F <> 0 then
        begin
          if K = 0 then FA[F] := V
          else if K = 1 then FB[F] := V
          else if K = 2 then FC[F] := V;
        end;
        Prev := V;
        Inc(K);
        J := J + W;
      end;
      if F <> 0 then
        AddEdge(Prev, First, F);
    end;
  end;
end;

procedure EraseShip;
var
  I: Integer;
begin
  SetColor(BgColor);
  for I := 1 to MaxEdges do
    if OldVis[I] then
    begin
      Line(OldX1[I], OldY1[I], OldX2[I], OldY2[I]);
      OldVis[I] := False;
    end;
end;

procedure LoadTetrahedron;
begin
  ShipColor := RGBToColor(255, 255, 0);
  AddVerts(
    'w0w0uMxe',
    'uwwwwwww',
    'w0u@wHwH');
  AddPolys(1, '012 023 031 132');
end;

procedure LoadCube;
begin
  ShipColor := RGBToColor(255, 85, 255);
  AddVerts(
    'x4uWuWx4x4uWuWx4',
    'uWuWuWuWx4x4x4x4',
    'uWuWx4x4uWuWx4x4');
  AddPolys(1, '0451 1562 2673 3740 0123 4765');
end;

procedure LoadDart;
begin
  ShipColor := RGBToColor(255, 255, 255);
  AddVerts(
    'w0w0w0vCwow0usx?w0',
    'w0vKwgw4w4w0wgwgv0',
    'xOvSvSvGvGuCuOuOuK');
  AddPolys(1, '041 024 032 013 514 542 523 531 36 56 47 57 18 58');
end;

procedure LoadRocket;
begin
  ShipColor := RGBToColor(255, 255, 0);
  AddVerts(
    'w0w0wsw0v?w0w0xcw0uO',
    'ukvWvWvWvWxkxGxGxGxG',
    'w0wsw0v?w0w0xcw0uOw0');
  AddPolys(1, '023 034 041 012 532 543 514 521 16 56 27 57 38 58 49 59');
end;

procedure LoadDeltaWedge;
begin
  ShipColor := RGBToColor(0, 255, 255);
  AddVerts(
    'w0vgwKu8xSvgwKuCxow0',
    'w0vGvGw8w8vCvCwswsws',
    'xSw?w?uSuSuCuCuCuCwS');
  AddPolys(1, '021 1265 013 153 042 246 039 094 978 379 498 5687 357 486');
end;

procedure LoadIcosahedron;
begin
  ShipColor := RGBToColor(255, 85, 255);
  AddVerts(
    'vewMvewMw0w0w0w0xixiuIuI',
    'xixiuIuIvewMvewMw0w0w0w0',
    'w0w0w0w0xixiuIuIvewMvewM');
  AddPolys(1, '05b 015 071 0a7 0ba 195 54b b2a a67 781 349 324 362 386 398 459 2b4 6a2 876 918');
end;

procedure LoadBattlezoneTank;
begin
  ShipColor := RGBToColor(85, 255, 85);
  AddVerts(
    'wHvjvjwHwMvevewMwuvyvywuwfvLw4vWvWw4vWvWw4w4',
    'wwwwwwwwwdwdwdwdvXvXvXvXvwvwvEvEvLvLvEvLvEvL',
    'uQuQxbxbututxzxzuVuVwMwMv9v9vFvFw1w1xoxoxoxo');
  AddPolys(1, '0321 0154 1265 2376 3047 4598 56a9 67ba 748b abcd 89dc 9ad 8cb efik ghlj fgji eklh ijlk');
end;

procedure LoadCobraMk3;
begin
  ShipColor := RGBToColor(0, 255, 255);
  AddVerts(
    'vEwmwmvEvkwGwGvkugusxKx?vkwGx4wGvkuWvsvQvQvswaw?w?wavMwewovCw0w0',
    'vUvUw8w8vAvAwkwkw4w4w4w4vEvEw4wmwmw4vQvQwawavQvQwawavMvMvEvEw0w0',
    'x?x?x?x?w8w8w8w8vouSvouSuOuOuOuOuOuOuMuMuMuMuMuMuMuMx4x4wswsx?xS');
  AddPolys(1, '0321 083 12a 0154 45dc 048 4c98 ch9 1a5 5abd dbe 3762 7gf6 387 789g g9h 26a 6fba feb cdefgh ijkl mnop qrst uv');
end;

procedure LoadDonut;
begin
  ShipColor := RGBToColor(255, 255, 0);
  AddVerts(
    'xuxgwOwAwOxgx2wTw@wrw@wTw0w0w0w0w0w0uYv7vrv@vrv7uyuKvcvqvcuKuYv7vrv@vrv7w0w0w0w0w0w0x2wTw@wrw@wT',
    'w0w0w0w0w0w0x2wTw@wrw@wTxuxgwOwAwOxgx2wTw@wrw@wTw0w0w0w0w0w0uYv7vrv@vrv7uyuKvcvqvcuKuYv7vrv@vrv7',
    'w0wowow0vCvCw0wowow0vCvCw0wowow0vCvCw0wowow0vCvCw0wowow0vCvCw0wowow0vCvCw0wowow0vCvCw0wowow0vCvC');
  AddPolys(1, '0176 1287 2398 34a9 45ba 506b 67dc 78ed 89fe 9agf abhg b6ch cdji dekj eflk fgml ghnm hcin ijpo jkqp klrq lmsr mnts niot opvu pqwv qrxw rsyx stzy touz uv@? vwA@ wxBA xyCB yzDC zu?D ?@FE @AGF ABHG BCIH');
  AddPolys(1, 'CDJI D?EJ EF10 FG21 GH32 HI43 IJ54 JE05');
end;

procedure LoadDeathStar;
begin
  ShipColor := RGBToColor(170, 170, 170);
  AddVerts(
    'w0w0vuvgvuw0wywKwyw0v6uIv6w0wUxiwUw0uTusuTw0x7x?x7w0uTusuTw0x7x?x7w0v6uIv6w0wUxiwUw0vuvgvuw0wywKwyw0v?vWvCvev4vovM',
    'usuCuCuCuCuCuCuCuCv8v8v8v8v8v8v8v8vSvSvSvSvSvSvSvSw8w8w8w8w8w8w8w8wSwSwSwSwSwSwSwSxoxoxoxoxoxoxoxox?vovivDvDviuVuV',
    'w0vgvuw0wywKwyw0vuuIv6w0wUxiwUw0v6usuTw0x7x?x7w0uTusuTw0x7x?x7w0uTuIv6w0wUxiwUw0v6vgvuw0wywKwyw0vuw0uWuBuxuGuXv3uS');
  AddPolys(1, '012 19a2 9hia pxyq xDEy DLE 023 2ab3 aijb qyzr yEFz ELF 034 3bc4 bjkc rz?s zFG? FLG 045 4cd5 ckld s?@t ?GH@ GLH 056 5de6 dlme t@Au @HIA HLI 067 6ef7 emnf uABv AIJB ILJ 078 7fg8 fnog vBCw BJKC JLK 081');
  AddPolys(1, '8g91 goh9 wCxp CKDx KLD MNOP MPQR MRSN');
end;

procedure LoadUtahTeapot;
begin
  ShipColor := RGBToColor(255, 85, 85);
  AddVerts(
    'w0w0vRvOvRw0w9wcw9w0vVvTvVw0w5w7w5w0vrvcvrw0w@wOw@w0viuZviw0wIx1wIw0vfuUvfw0wLx6wLw0vrvcvrw0w@wOw@wWwVwWwVxjxoxtxoxqxyxExyxzxHxSxHv8vavcvauGuCu?uCuyusunusuBu?uwu?uUuWuYuW',
    'vcvgvgvgvgvgvgvgvgvrvrvrvrvrvrvrvrvAvAvAvAvAvAvAvAw1w1w1w1w1w1w1w1wqwqwqwqwqwqwqwqwOwOwOwOwOwOwOwOw8wmw@wmvXw4wbw4vEvFvGvFv?vzvzvzvNvJvFvJvOvKvHvKvVvVvVvVwawewhwewqwww@ww',
    'w0vOvRw0w9wcw9w0vRvTvVw0w5w7w5w0vVvcvrw0w@wOw@w0vruZviw0wIx1wIw0viuUvfw0wLx6wLw0vfvcvrw0w@wOw@w0vrw0vJw0whw0vNw0wdw0vTw0w7w0vVw0w5w0vSw0w8w0vSw0w8w0vSw0w8w0vSw0w8w0vSw0w8');
  AddPolys(1, '012 19a2 9hia hpqi pxyq xDEy 023 2ab3 aijb iqrj qyzr yEFz 034 3bc4 bjkc jrsk rz?s zFG? 045 4cd5 ckld kstl s?@t ?GH@ 056 5de6 dlme ltum t@Au @HIA 067 6ef7 emnf muvn uABv AIJB 078 7fg8 fnog nvwo vBCw');
  AddPolys(1, 'BJKC 081 8g91 goh9 owph wCxp CKDx DKJIHGFE LPQM MQRN NRSO OSPL PTUQ QUVR RVWS SWTP TXYU UYZV');
  AddPolys(2, '0V0Z100W 0W100X0T 11151612 12161713 13171814 14181511 15191a16 161a1b17 171b1c18 181c1915 191d1e1a 1a1e1f1b 1b1f1g1c 1c1g1d19 1d1h1i1e 1e1i1j1f 1f1j1k1g 1g1k1h1d');
end;

procedure LoadModel(Id: Integer);
begin
  EraseShip;
  NumVerts := 0;
  NumFaces := 0;
  NumEdges := 0;

  case Id of
    0: LoadTetrahedron;
    1: LoadCube;
    2: LoadDart;
    3: LoadRocket;
    4: LoadDeltaWedge;
    5: LoadIcosahedron;
    6: LoadBattlezoneTank;
    7: LoadCobraMk3;
    8: LoadDonut;
    9: LoadDeathStar;
    10: LoadUtahTeapot;
  end;
end;

{ R = Rz(ZAng) * Rx(XAng) * Ry(YAng): turntable spin around Y, tilted by pitch X }
procedure BuildMatrix(XAng, YAng, ZAng: Integer);
var
  Sx, Cx, Sy, Cy, Sz, Cz: Integer;
  T10, T12: Integer;
begin
  Sx := ISin(XAng); Cx := ICos(XAng);
  Sy := ISin(YAng); Cy := ICos(YAng);
  Sz := ISin(ZAng); Cz := ICos(ZAng);

  T10 := Sar7(Sx * Sy);
  T12 := -Sar7(Sx * Cy);

  R00 := Sar7(Cz * Cy - Sz * T10);
  R01 := -Sar7(Sz * Cx);
  R02 := Sar7(Cz * Sy - Sz * T12);

  R10 := Sar7(Sz * Cy + Cz * T10);
  R11 := Sar7(Cz * Cx);
  R12 := Sar7(Sz * Sy + Cz * T12);

  R20 := -Sar7(Cx * Sy);
  R21 := Sx;
  R22 := Sar7(Cx * Cy);
end;

procedure ProjectShip;
var
  I, X, Y, Z, Rx, Ry, Rz, ZDiv: Integer;
  A, B, C, Cross: Integer;
begin
  for I := 1 to NumVerts do
  begin
    X := VX[I];
    Y := VY[I];
    Z := VZ[I];
    Rx := Sar7(X * R00 + Y * R01 + Z * R02);
    Ry := Sar7(X * R10 + Y * R11 + Z * R12);
    Rz := Sar7(X * R20 + Y * R21 + Z * R22);
    ZDiv := 180 + (Rz div 2);
    if ZDiv < 40 then ZDiv := 40;
    PX[I] := CenterX + (Rx * Scale) div ZDiv;
    PY[I] := CenterY + (Ry * Scale) div ZDiv;
  end;

  for I := 1 to NumFaces do
  begin
    A := FA[I];
    B := FB[I];
    C := FC[I];
    Cross := (PX[B] - PX[A]) * (PY[C] - PY[A])
           - (PY[B] - PY[A]) * (PX[C] - PX[A]);
    FaceVis[I] := Cross > 0;
  end;
end;

procedure RenderShip;
var
  I, X1, Y1, X2, Y2: Integer;
  Vis: Boolean;
begin
  for I := 1 to NumEdges do
  begin
    if EF0[I] = 0 then
      Vis := True
    else
      Vis := FaceVis[EF0[I]] or FaceVis[EF1[I]];
    if OldVis[I] then
    begin
      SetColor(BgColor);
      Line(OldX1[I], OldY1[I], OldX2[I], OldY2[I]);
      OldVis[I] := False;
    end;
    if Vis then
    begin
      X1 := PX[EV0[I]];
      Y1 := PY[EV0[I]];
      X2 := PX[EV1[I]];
      Y2 := PY[EV1[I]];
      SetColor(ShipColor);
      Line(X1, Y1, X2, Y2);
      OldX1[I] := X1;
      OldY1[I] := Y1;
      OldX2[I] := X2;
      OldY2[I] := Y2;
      OldVis[I] := True;
    end;
  end;
end;

var
  Ch: Char;
  I, Model, PrevAx, PrevAy, PrevAz, FrameCnt: Integer;
  HintX, HintY, HintH, TargetH, HintColor: Integer;
  Hint: String[24];
  Now, RotStart, Elapsed, FrameT0, FrameMs, AvgFrameMs: Real;
  Running: Boolean;

begin
  OpenGraph(640, 480, 16);
  Hint := 'Space: Next   Q: Quit';
  HintH := TextHeight(Hint);
  HintY := ((GetMaxY + 1) div HintH - 1) * HintH;
  HintX := ((GetMaxX + 1) - TextWidth(Hint)) div 2;
  if HintX < 0 then HintX := 0;
  CenterX := (GetMaxX + 1) div 2;
  CenterY := HintY div 2;
  if HintY < 100 then
    TargetH := (HintY * 85) div 100
  else
    TargetH := (HintY * 6) div 10;
  Scale := (TargetH * 17) div 20;
  BgColor := RGBToColor(0, 0, 0);
  HintColor := RGBToColor(170, 170, 170);
  Border(0);
  TextBackground(Black);
  ClrScr;
  SetColor(HintColor);
  OutTextXY(HintX, HintY, Hint);

  for I := 1 to MaxEdges do
    OldVis[I] := False;
  Model := 0;
  LoadModel(Model);
  Ax := 16;
  Ay := 0;
  Az := 0;
  PrevAx := -1;
  PrevAy := -1;
  PrevAz := -1;
  FrameCnt := 0;
  AvgFrameMs := 0.0;
  RotStart := GetTickCount;
  Running := True;

  while Running do
  begin
    Now := GetTickCount;
    Elapsed := Now - RotStart;
    while Elapsed >= RotPeriodMs do
    begin
      RotStart := RotStart + RotPeriodMs;
      Elapsed := Now - RotStart;
    end;
    if Elapsed < 0.0 then
    begin
      RotStart := Now;
      Elapsed := 0.0;
    end;
    Ay := Trunc(Elapsed * 256.0 / RotPeriodMs) and 255;

    if (Ax <> PrevAx) or (Ay <> PrevAy) or (Az <> PrevAz) then
    begin
      FrameT0 := GetTickCount;
      BuildMatrix(Ax, Ay, Az);
      ProjectShip;
      RenderShip;
      FrameMs := GetTickCount - FrameT0;
      if (FrameCnt > 0) and (FrameMs >= 0.0) then
      begin
        if FrameCnt = 1 then
          AvgFrameMs := FrameMs
        else
          AvgFrameMs := (AvgFrameMs * 3.0 + FrameMs) * 0.25;
      end;
      if FrameCnt < 100 then Inc(FrameCnt);
      PrevAx := Ax;
      PrevAy := Ay;
      PrevAz := Az;
    end;

    if KeyPressed then
    begin
      Ch := ReadKey;
      if (Ch = ' ') or (Ch = #13) then
      begin
        if (Model > 0) and (FrameCnt >= 2) and (AvgFrameMs > MaxFrameMs) then
          Model := 0
        else
          Model := (Model + 1) mod NumModels;
        LoadModel(Model);
        PrevAy := -1;
        FrameCnt := 0;
        AvgFrameMs := 0.0;
      end
      else if (Ch = 'q') or (Ch = 'Q') or (Ch = #27) then
        Running := False;
    end;
  end;

  TextBackground(RGBToColor(0, 0, 0));
  SetColor(RGBToColor(255, 255, 255));
  ClrScr;
  CloseGraph;
end.
