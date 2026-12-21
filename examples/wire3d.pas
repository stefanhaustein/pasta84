program Wire3D;

{$A+,U-}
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

{ Base-62 decoder: '0'..'9' -> 0..9, 'A'..'Z' -> 10..35, 'a'..'z' -> 36..61 }
function Dec62(C: Char): Integer;
begin
  if C <= '9' then
    Dec62 := Ord(C) - Ord('0')
  else if C <= 'Z' then
    Dec62 := Ord(C) - Ord('A') + 10
  else
    Dec62 := Ord(C) - Ord('a') + 36;
end;

function Dec62Pair(var S: String; I: Integer): Integer;
begin
  Dec62Pair := Dec62(S[I]) * 62 + Dec62(S[I + 1]);
end;

{ Decode 2 base-62 chars per component from separate X, Y, Z strings }
procedure AddVerts(XS, YS, ZS: String);
var
  I, N: Integer;
begin
  N := Length(XS);
  I := 1;
  while I + 1 <= N do
  begin
    Inc(NumVerts);
    VX[NumVerts] := Dec62Pair(XS, I) - 1922;
    VY[NumVerts] := Dec62Pair(YS, I) - 1922;
    VZ[NumVerts] := Dec62Pair(ZS, I) - 1922;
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

{ Space-separated 2-char base-62 tokens: 4 chars = unculled line, 6+ chars = face }
procedure AddPolys(S: String);
var
  I, N, Start, Len, J, F: Integer;
  A, B: Byte;
begin
  N := Length(S);
  I := 1;
  while I <= N do
  begin
    while (I <= N) and (S[I] = ' ') do Inc(I);
    Start := I;
    while (I <= N) and (S[I] <> ' ') do Inc(I);
    Len := I - Start;
    if Len = 4 then
      AddEdge(Dec62Pair(S, Start) + 1, Dec62Pair(S, Start + 2) + 1, 0)
    else if Len >= 6 then
    begin
      Inc(NumFaces);
      F := NumFaces;
      FA[F] := Dec62Pair(S, Start) + 1;
      FB[F] := Dec62Pair(S, Start + 2) + 1;
      FC[F] := Dec62Pair(S, Start + 4) + 1;
      J := 0;
      while J < Len do
      begin
        A := Dec62Pair(S, Start + J) + 1;
        if J + 2 < Len then
          B := Dec62Pair(S, Start + J + 2) + 1
        else
          B := Dec62Pair(S, Start) + 1;
        AddEdge(A, B, F);
        J := J + 2;
      end;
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
    'V0V0TkWG',
    'TSVWVWVW',
    'V0TXVjVj');
  AddPolys('000102 000203 000301 010302');
end;

procedure LoadCube;
begin
  ShipColor := RGBToColor(255, 85, 255);
  AddVerts(
    'W6TuTuW6W6TuTuW6',
    'TuTuTuTuW6W6W6W6',
    'TuTuW6W6TuTuW6W6');
  AddPolys('00040501 01050602 02060703 03070400 00010203 04070605');
end;

procedure LoadDart;
begin
  ShipColor := RGBToColor(255, 255, 255);
  AddVerts(
    'V0V0V0UcVOV0TOWcV0',
    'V0UkVGV4V4V0VGVGTy',
    'WsUsUsUgUgTaTmTmTi');
  AddPolys('000401 000204 000302 000103 050104 050402 050203 050301 0306 0506 0407 0507 0108 0508');
end;

procedure LoadRocket;
begin
  ShipColor := RGBToColor(255, 255, 0);
  AddVerts(
    'V0V0VSV0UYV0V0WEV0Tm',
    'TGUwUwUwUwWMWkWkWkWk',
    'V0VSV0UYV0V0WEV0TmV0');
  AddPolys('000203 000304 000401 000102 050302 050403 050104 050201 0106 0506 0207 0507 0308 0508 0409 0509');
end;

procedure LoadDeltaWedge;
begin
  ShipColor := RGBToColor(0, 255, 255);
  AddVerts(
    'V0UEVmT4WwUEVmTaWQV0',
    'V0UgUgV8V8UcUcVSVSVS',
    'WwVaVaTqTqTaTaTaTaVu');
  AddPolys('000201 01020605 000103 010503 000402 020406 000309 000904 090708 030709 040908 05060807 030507 040806');
end;

procedure LoadIcosahedron;
begin
  ShipColor := RGBToColor(255, 85, 255);
  AddVerts(
    'UCVoUCVoV0V0V0V0WKWKTgTg',
    'WKWKTgTgUCVoUCVoV0V0V0V0',
    'V0V0V0V0WKWKTgTgUCVoUCVo');
  AddPolys('00050B 000105 000701 000A07 000B0A 010905 05040B 0B020A 0A0607 070801 030409 030204 030602 030806 030908 040509 020B04 060A02 080706 090108');
end;

procedure LoadBattlezoneTank;
begin
  ShipColor := RGBToColor(0, 255, 0);
  AddVerts(
    'VjUHUHVjVoUCUCVoVUUWUWVUVFUlV4UwUwV4UwUwV4V4',
    'VWVWVWVWVDVDVDVDUxUxUxUxUUUUUeUeUlUlUeUlUeUl',
    'ToToWDWDTPTPWbWbTtTtVoVoU7U7UfUfV1V1WQWQWQWQ');
  AddPolys('00030201 00010504 01020605 02030706 03000407 04050908 05060A09 06070B0A 0704080B 0A0B0C0D 08090D0C 090A0D 080C0B 0E0F0I0K 0G0H0L0J 0F0G0J0I 0E0K0L0H 0I0J0L0K');
end;

procedure LoadCobraMk3;
begin
  ShipColor := RGBToColor(0, 255, 255);
  AddVerts(
    'UeVMVMUeUIViViUITCTOWoWcUIViW6ViUITuUQUqUqUQVAVaVaVAUmVEVOUcV0V0',
    'UuUuV8V8UaUaVKVKV4V4V4V4UeUeV4VMVMV4UqUqVAVAUqUqVAVAUmUmUeUeV0V0',
    'WcWcWcWcV8V8V8V8UMTqUMTqTmTmTmTmTmTmTkTkTkTkTkTkTkTkW6W6VSVSWcWw');
  AddPolys('00030201 000803 01020A 00010504 04050D0C 000408 040C0908 0C0H09 010A05 050A0B0D 0D0B0E 03070602 070G0F06 030807 0708090G 0G090H 02060A 060F0B0A 0F0E0B 0C0D0E0F0G0H 0I0J0K0L 0M0N0O0P 0Q0R0S0T 0U0V');
end;

procedure LoadDonut;
begin
  ShipColor := RGBToColor(255, 255, 0);
  AddVerts(
    'WWWIVqVcVqWIW4VvVbVRVbVvV0V0V0V0V0V0TwU5UPUZUPU5TUTiUAUOUATiTwU5UPUZUPU5V0V0V0V0V0V0W4VvVbVRVbVv',
    'V0V0V0V0V0V0W4VvVbVRVbVvWWWIVqVcVqWIW4VvVbVRVbVvV0V0V0V0V0V0TwU5UPUZUPU5TUTiUAUOUATiTwU5UPUZUPU5',
    'V0VOVOV0UcUcV0VOVOV0UcUcV0VOVOV0UcUcV0VOVOV0UcUcV0VOVOV0UcUcV0VOVOV0UcUcV0VOVOV0UcUcV0VOVOV0UcUc');
  AddPolys('00010706 01020807 02030908 03040A09 04050B0A 0500060B 06070D0C 07080E0D 08090F0E 090A0G0F 0A0B0H0G 0B060C0H 0C0D0J0I 0D0E0K0J 0E0F0L0K 0F0G0M0L 0G0H0N0M 0H0C0I0N 0I0J0P0O 0J0K0Q0P 0K0L0R0Q 0L0M0S0R');
  AddPolys('0M0N0T0S 0N0I0O0T 0O0P0V0U 0P0Q0W0V 0Q0R0X0W 0R0S0Y0X 0S0T0Z0Y 0T0O0U0Z 0U0V0b0a 0V0W0c0b 0W0X0d0c 0X0Y0e0d 0Y0Z0f0e 0Z0U0a0f 0a0b0h0g 0b0c0i0h 0c0d0j0i 0d0e0k0j 0e0f0l0k 0f0a0g0l 0g0h0100 0h0i0201');
  AddPolys('0i0j0302 0j0k0403 0k0l0504 0l0g0005');
end;

procedure LoadDeathStar;
begin
  ShipColor := RGBToColor(170, 170, 170);
  AddVerts(
    'V0V0USUEUSV0VYVmVYV0U4TgU4V0VwWKVwV0TrTOTrV0W9WcW9V0TrTOTrV0W9WcW9V0U4TgU4V0VwWKVwV0USUEUSV0VYVmVYV0UYUwUcUCU2UMUm',
    'TOTaTaTaTaTaTaTaTaU6U6U6U6U6U6U6U6UsUsUsUsUsUsUsUsV8V8V8V8V8V8V8V8VuVuVuVuVuVuVuVuWQWQWQWQWQWQWQWQWcUMUGUdUdUGTtTt',
    'V0UEUSV0VYVmVYV0USTgU4V0VwWKVwV0U4TOTrV0W9WcW9V0TrTOTrV0W9WcW9V0TrTgU4V0VwWKVwV0U4UEUSV0VYVmVYV0USV0TuTZTTTeTvU1Tq');
  AddPolys('000102 01090A02 090H0I0A 0P0X0Y0Q 0X0f0g0Y 0f0n0g 000203 020A0B03 0A0I0J0B 0Q0Y0Z0R 0Y0g0h0Z 0g0n0h 000304 030B0C04 0B0J0K0C 0R0Z0a0S 0Z0h0i0a 0h0n0i 000405 040C0D05 0C0K0L0D 0S0a0b0T 0a0i0j0b 0i0n0j');
  AddPolys('000506 050D0E06 0D0L0M0E 0T0b0c0U 0b0j0k0c 0j0n0k 000607 060E0F07 0E0M0N0F 0U0c0d0V 0c0k0l0d 0k0n0l 000708 070F0G08 0F0N0O0G 0V0d0e0W 0d0l0m0e 0l0n0m 000801 080G0901 0G0O0H09 0W0e0X0P 0e0m0f0X 0m0n0f');
  AddPolys('0o0p0q0r 0o0r0s0t 0o0t0u0p');
end;

procedure LoadUtahTeapot;
begin
  ShipColor := RGBToColor(255, 85, 85);
  AddVerts(
    'V0V0UrUoUrV0V9VCV9V0UvUtUvV0V5V7V5V0UPUAUPV0VbVqVbV0UGTxUGV0VkW3VkV0UDTsUDV0VnW8VnV0UPUAUPV0VbVqVbVyVxVyVxWLWQWVWQWSWaWiWaWbWlWwWlU6U8UAU8TeTaTWTaTUTOTJTOTZTWTSTWTsTuTwTu',
    'UAUEUEUEUEUEUEUEUEUPUPUPUPUPUPUPUPUaUaUaUaUaUaUaUaV1V1V1V1V1V1V1V1VQVQVQVQVQVQVQVQVqVqVqVqVqVqVqVqV8VMVbVMUxV4VBV4UeUfUgUfUYUXUXUXUnUjUfUjUoUkUhUkUvUvUvUvVAVEVHVEVQVWVbVW',
    'V0UoUrV0V9VCV9V0UrUtUvV0V5V7V5V0UvUAUPV0VbVqVbV0UPTxUGV0VkW3VkV0UGTsUDV0VnW8VnV0UDUAUPV0VbVqVbV0UPV0UjV0VHV0UnV0VDV0UtV0V7V0UvV0V5V0UsV0V8V0UsV0V8V0UsV0V8V0UsV0V8V0UsV0V8');
  AddPolys('000102 01090A02 090H0I0A 0H0P0Q0I 0P0X0Y0Q 0X0f0g0Y 000203 020A0B03 0A0I0J0B 0I0Q0R0J 0Q0Y0Z0R 0Y0g0h0Z 000304 030B0C04 0B0J0K0C 0J0R0S0K 0R0Z0a0S 0Z0h0i0a 000405 040C0D05 0C0K0L0D 0K0S0T0L 0S0a0b0T');
  AddPolys('0a0i0j0b 000506 050D0E06 0D0L0M0E 0L0T0U0M 0T0b0c0U 0b0j0k0c 000607 060E0F07 0E0M0N0F 0M0U0V0N 0U0c0d0V 0c0k0l0d 000708 070F0G08 0F0N0O0G 0N0V0W0O 0V0d0e0W 0d0l0m0e 000801 080G0901 0G0O0H09 0O0W0P0H');
  AddPolys('0W0e0X0P 0e0m0f0X 0f0m0l0k0j0i0h0g 0n0r0s0o 0o0s0t0p 0p0t0u0q 0q0u0r0n 0r0v0w0s 0s0w0x0t 0t0x0y0u 0u0y0v0r 0v0z100w 0w10110x 0x11120y 0y120z0v 13171814 14181915 15191A16 161A1713 171B1C18 181C1D19');
  AddPolys('191D1E1A 1A1E1B17 1B1F1G1C 1C1G1H1D 1D1H1I1E 1E1I1F1B 1F1J1K1G 1G1K1L1H 1H1L1M1I 1I1M1J1F');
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
  HintX, HintY, HintH, TargetH, HintColor, CharW, FpsNumX, FpsFrames: Integer;
  Hint: String[24];
  OldFps: array[1..3] of Char;
  Now, RotStart, Elapsed, FrameT0, FrameMs, AvgFrameMs, FpsStart, FpsDt: Real;
  Running, FpsShown: Boolean;

procedure UpdateFps(Fps: Integer);
var
  I, X: Integer;
  NewFps: array[1..3] of Char;
  OneCh: String[1];
begin
  NewFps[1] := ' ';
  NewFps[2] := ' ';
  NewFps[3] := ' ';
  if Fps >= 0 then
  begin
    if not FpsShown then
    begin
      SetColor(HintColor);
      OutTextXY(0, 0, 'FPS: ');
      FpsShown := True;
    end;
    if Fps > 999 then Fps := 999;
    if Fps >= 100 then
    begin
      NewFps[1] := Chr(Ord('0') + (Fps div 100));
      NewFps[2] := Chr(Ord('0') + ((Fps div 10) mod 10));
      NewFps[3] := Chr(Ord('0') + (Fps mod 10));
    end
    else if Fps >= 10 then
    begin
      NewFps[1] := Chr(Ord('0') + (Fps div 10));
      NewFps[2] := Chr(Ord('0') + (Fps mod 10));
    end
    else
      NewFps[1] := Chr(Ord('0') + Fps);
  end;

  OneCh := ' ';
  for I := 1 to 3 do
    if NewFps[I] <> OldFps[I] then
    begin
      X := FpsNumX + (I - 1) * CharW;
      if OldFps[I] <> ' ' then
      begin
        OneCh[1] := OldFps[I];
        SetColor(BgColor);
        OutTextXY(X, 0, OneCh);
      end;
      if NewFps[I] <> ' ' then
      begin
        OneCh[1] := NewFps[I];
        SetColor(HintColor);
        OutTextXY(X, 0, OneCh);
      end;
      OldFps[I] := NewFps[I];
    end;
end;

begin
  OpenGraph(640, 480, 16);
  Hint := 'Space: Next   Q: Quit';
  HintH := TextHeight(Hint);
  CharW := TextWidth('0');
  FpsNumX := TextWidth('FPS: ');
  HintY := ((GetMaxY + 1) div HintH - 1) * HintH;
  HintX := ((GetMaxX + 1) - TextWidth(Hint)) div 2;
  if HintX < 0 then HintX := 0;
  CenterX := (GetMaxX + 1) div 2;
  CenterY := HintY div 2;
  if HintY < 100 then
    TargetH := (HintY * 85) div 100
  else if SizeOf(Integer) >= 3 then
    TargetH := (HintY * 7) div 10
  else
    TargetH := (HintY * 4) div 10;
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
  FpsStart := RotStart;
  FpsFrames := 0;
  FpsShown := False;
  OldFps[1] := ' ';
  OldFps[2] := ' ';
  OldFps[3] := ' ';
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
      Inc(FpsFrames);
    end;

    FpsDt := Now - FpsStart;
    if FpsDt >= 1000.0 then
    begin
      UpdateFps(Trunc(FpsFrames * 1000.0 / FpsDt + 0.5));
      FpsFrames := 0;
      FpsStart := Now;
    end
    else if FpsDt < 0.0 then
    begin
      FpsFrames := 0;
      FpsStart := Now;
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
        if FpsShown then UpdateFps(-1);
        FpsFrames := 0;
        FpsStart := Now;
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
