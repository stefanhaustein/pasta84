program Wire3D;

{$A+,U-}
{$i graph.pas}

const
  MaxVerts = 20;
  MaxFaces = 14;
  MaxEdges = 28;
  NumModels = 4;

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

  { Model 0: Delta Wedge (10 verts, 14 faces, 22 edges) }
  M0VX: array[0..9] of Integer = (  0, -24,  24, -60,  60, -24,  24, -44,  44,   0);
  M0VY: array[0..9] of Integer = (  0, -10, -10,   4,   4, -12, -12,  14,  14,  14);
  M0VZ: array[0..9] of Integer = ( 60,  18,  18, -36, -36, -44, -44, -44, -44,  28);
  M0FA: array[0..13] of Byte = (0, 1, 0, 1, 0, 2, 0, 0, 9, 3, 4, 5, 3, 4);
  M0FB: array[0..13] of Byte = (2, 2, 1, 5, 4, 4, 3, 9, 7, 7, 9, 6, 5, 8);
  M0FC: array[0..13] of Byte = (1, 6, 3, 3, 2, 6, 9, 4, 8, 9, 8, 8, 7, 6);
  M0EV0: array[0..21] of Byte = (0, 0, 1, 0, 0, 0, 1, 2, 1, 2, 5, 3, 4, 3, 4, 5, 6, 7, 3, 4, 7, 8);
  M0EV1: array[0..21] of Byte = (1, 2, 2, 3, 4, 9, 3, 4, 5, 6, 6, 5, 6, 7, 8, 7, 8, 8, 9, 9, 9, 9);
  M0EF0: array[0..21] of Byte = (0, 0, 0, 2, 4, 6, 2, 4, 1, 1, 1, 3, 5, 9,10,11,11, 8, 6, 7, 8, 8);
  M0EF1: array[0..21] of Byte = (2, 4, 1, 6, 7, 7, 3, 5, 3, 5,11,12,13,12,13,12,13,11, 9,10, 9,10);

  { Model 1: Hex-Wing Fighter (18 verts, 8 faces, 26 edges) }
  M1VX: array[0..17] of Integer = (
      0,   0, -14,  14,   0,   0,
    -42, -42, -42, -42, -42, -42,
     42,  42,  42,  42,  42,  42
  );
  M1VY: array[0..17] of Integer = (
    -14,  14,   0,   0,   0,   0,
    -40, -40,   0,  40,  40,   0,
    -40, -40,   0,  40,  40,   0
  );
  M1VZ: array[0..17] of Integer = (
      0,   0,   0,   0,  16, -16,
    -18,  18,  34,  18, -18, -34,
    -18,  18,  34,  18, -18, -34
  );
  M1FA: array[0..7] of Byte = (0, 0, 0, 0, 1, 1, 1, 1);
  M1FB: array[0..7] of Byte = (4, 3, 5, 2, 2, 4, 3, 5);
  M1FC: array[0..7] of Byte = (2, 4, 3, 5, 4, 3, 5, 2);
  M1EV0: array[0..25] of Byte = (
    0, 0, 0, 0, 1, 1, 1, 1, 4, 3, 5, 2,
    6, 7, 8, 9,10,11,
   12,13,14,15,16,17,
    2, 3
  );
  M1EV1: array[0..25] of Byte = (
    2, 4, 3, 5, 2, 4, 3, 5, 3, 5, 2, 4,
    7, 8, 9,10,11, 6,
   13,14,15,16,17,12,
    8,14
  );
  M1EF0: array[0..25] of Byte = (
    0, 0, 1, 2, 4, 4, 5, 6, 1, 2, 3, 0,
  255,255,255,255,255,255,
  255,255,255,255,255,255,
  255,255
  );
  M1EF1: array[0..25] of Byte = (
    3, 1, 2, 3, 7, 5, 6, 7, 5, 6, 7, 4,
  255,255,255,255,255,255,
  255,255,255,255,255,255,
  255,255
  );

  { Model 2: Cross-Wing Fighter (10 verts, 8 faces, 20 edges) }
  M2VX: array[0..9] of Integer = (  0,   0,   0, -10,  10,   0, -48,  48, -48,  48);
  M2VY: array[0..9] of Integer = (  0, -10,  10,   0,   0,   0, -28, -28,  28,  28);
  M2VZ: array[0..9] of Integer = ( 56,   4,   4,   4,   4, -44, -36, -36, -36, -36);
  M2FA: array[0..7] of Byte = (0, 0, 0, 0, 5, 5, 5, 5);
  M2FB: array[0..7] of Byte = (4, 2, 3, 1, 1, 4, 2, 3);
  M2FC: array[0..7] of Byte = (1, 4, 2, 3, 4, 2, 3, 1);
  M2EV0: array[0..19] of Byte = (0, 0, 0, 0, 5, 5, 5, 5, 1, 4, 2, 3, 1, 5, 1, 5, 2, 5, 2, 5);
  M2EV1: array[0..19] of Byte = (1, 4, 2, 3, 1, 4, 2, 3, 4, 2, 3, 1, 6, 6, 7, 7, 8, 8, 9, 9);
  M2EF0: array[0..19] of Byte = (0, 0, 1, 2, 4, 5, 6, 7, 0, 1, 2, 3,255,255,255,255,255,255,255,255);
  M2EF1: array[0..19] of Byte = (3, 1, 2, 3, 7, 4, 5, 6, 4, 5, 6, 7,255,255,255,255,255,255,255,255);

  { Model 3: Dorsal-Fin Dart (9 verts, 8 faces, 18 edges) }
  M3VX: array[0..8] of Integer = (  0,   0,   0, -12,  12,   0, -50,  50,   0);
  M3VY: array[0..8] of Integer = (  0,  -8,   8,   2,   2,   0,   8,   8, -32);
  M3VZ: array[0..8] of Integer = ( 58,  -4,  -4, -10, -10, -44, -38, -38, -40);
  M3FA: array[0..7] of Byte = (0, 0, 0, 0, 5, 5, 5, 5);
  M3FB: array[0..7] of Byte = (4, 2, 3, 1, 1, 4, 2, 3);
  M3FC: array[0..7] of Byte = (1, 4, 2, 3, 4, 2, 3, 1);
  M3EV0: array[0..17] of Byte = (0, 0, 0, 0, 5, 5, 5, 5, 1, 4, 2, 3, 3, 5, 4, 5, 1, 5);
  M3EV1: array[0..17] of Byte = (1, 4, 2, 3, 1, 4, 2, 3, 4, 2, 3, 1, 6, 6, 7, 7, 8, 8);
  M3EF0: array[0..17] of Byte = (0, 0, 1, 2, 4, 5, 6, 7, 0, 1, 2, 3,255,255,255,255,255,255);
  M3EF1: array[0..17] of Byte = (3, 1, 2, 3, 7, 4, 5, 6, 4, 5, 6, 7,255,255,255,255,255,255);

var
  VX, VY, VZ: array[0..19] of Integer;
  FA, FB, FC: array[0..13] of Byte;
  EV0, EV1, EF0, EF1: array[0..27] of Byte;
  NumVerts, NumFaces, NumEdges: Integer;
  ShipColor: Integer;

  PX, PY: array[0..19] of Integer;
  FaceVis: array[0..13] of Boolean;
  OldX1, OldY1, OldX2, OldY2: array[0..27] of Integer;
  OldCnt: Integer;

  R00, R01, R02, R10, R11, R12, R20, R21, R22: Integer;
  Ax, Ay, Az, CenterX, CenterY: Integer;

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

procedure LoadModel(Id: Integer);
var
  I: Integer;
begin
  if Id = 0 then
  begin
    NumVerts := 10; NumFaces := 14; NumEdges := 22; ShipColor := RGBToColor(0, 255, 255);
    for I := 0 to 9 do begin VX[I] := M0VX[I]; VY[I] := M0VY[I]; VZ[I] := M0VZ[I]; end;
    for I := 0 to 13 do begin FA[I] := M0FA[I]; FB[I] := M0FB[I]; FC[I] := M0FC[I]; end;
    for I := 0 to 21 do begin EV0[I] := M0EV0[I]; EV1[I] := M0EV1[I]; EF0[I] := M0EF0[I]; EF1[I] := M0EF1[I]; end;
  end
  else if Id = 1 then
  begin
    NumVerts := 18; NumFaces := 8; NumEdges := 26; ShipColor := RGBToColor(0, 255, 0);
    for I := 0 to 17 do begin VX[I] := M1VX[I]; VY[I] := M1VY[I]; VZ[I] := M1VZ[I]; end;
    for I := 0 to 7 do begin FA[I] := M1FA[I]; FB[I] := M1FB[I]; FC[I] := M1FC[I]; end;
    for I := 0 to 25 do begin EV0[I] := M1EV0[I]; EV1[I] := M1EV1[I]; EF0[I] := M1EF0[I]; EF1[I] := M1EF1[I]; end;
  end
  else if Id = 2 then
  begin
    NumVerts := 10; NumFaces := 8; NumEdges := 20; ShipColor := RGBToColor(255, 255, 0);
    for I := 0 to 9 do begin VX[I] := M2VX[I]; VY[I] := M2VY[I]; VZ[I] := M2VZ[I]; end;
    for I := 0 to 7 do begin FA[I] := M2FA[I]; FB[I] := M2FB[I]; FC[I] := M2FC[I]; end;
    for I := 0 to 19 do begin EV0[I] := M2EV0[I]; EV1[I] := M2EV1[I]; EF0[I] := M2EF0[I]; EF1[I] := M2EF1[I]; end;
  end
  else
  begin
    NumVerts := 9; NumFaces := 8; NumEdges := 18; ShipColor := RGBToColor(255, 255, 255);
    for I := 0 to 8 do begin VX[I] := M3VX[I]; VY[I] := M3VY[I]; VZ[I] := M3VZ[I]; end;
    for I := 0 to 7 do begin FA[I] := M3FA[I]; FB[I] := M3FB[I]; FC[I] := M3FC[I]; end;
    for I := 0 to 17 do begin EV0[I] := M3EV0[I]; EV1[I] := M3EV1[I]; EF0[I] := M3EF0[I]; EF1[I] := M3EF1[I]; end;
  end;
end;

procedure BuildMatrix(XAng, YAng, ZAng: Integer);
var
  Sx, Cx, Sy, Cy, Sz, Cz: Integer;
  T01, T02: Integer;
begin
  Sx := ISin(XAng); Cx := ICos(XAng);
  Sy := ISin(YAng); Cy := ICos(YAng);
  Sz := ISin(ZAng); Cz := ICos(ZAng);

  T01 := Sar7(Sy * Sx);
  T02 := Sar7(Sy * Cx);

  R00 := Sar7(Cz * Cy);
  R01 := Sar7(Cz * T01 - Sz * Cx);
  R02 := Sar7(Cz * T02 + Sz * Sx);

  R10 := Sar7(Sz * Cy);
  R11 := Sar7(Sz * T01 + Cz * Cx);
  R12 := Sar7(Sz * T02 - Cz * Sx);

  R20 := -Sy;
  R21 := Sar7(Cy * Sx);
  R22 := Sar7(Cy * Cx);
end;

procedure ProjectShip;
var
  I, X, Y, Z, Rx, Ry, Rz, ZDiv: Integer;
  A, B, C, Cross: Integer;
begin
  for I := 0 to NumVerts - 1 do
  begin
    X := VX[I];
    Y := VY[I];
    Z := VZ[I];
    Rx := Sar7(X * R00 + Y * R01 + Z * R02);
    Ry := Sar7(X * R10 + Y * R11 + Z * R12);
    Rz := Sar7(X * R20 + Y * R21 + Z * R22);
    ZDiv := 180 + Rz;
    if ZDiv < 40 then ZDiv := 40;
    PX[I] := CenterX + (Rx * 140) div ZDiv;
    PY[I] := CenterY + (Ry * 140) div ZDiv;
  end;

  for I := 0 to NumFaces - 1 do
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
  I, NewCnt, X1, Y1, X2, Y2: Integer;
  Vis: Boolean;
begin
  SetColor(RGBToColor(0, 0, 0));
  for I := 0 to OldCnt - 1 do
    Line(OldX1[I], OldY1[I], OldX2[I], OldY2[I]);

  SetColor(ShipColor);
  NewCnt := 0;
  for I := 0 to NumEdges - 1 do
  begin
    if EF0[I] = 255 then
      Vis := True
    else
      Vis := FaceVis[EF0[I]] or FaceVis[EF1[I]];
    if Vis then
    begin
      X1 := PX[EV0[I]];
      Y1 := PY[EV0[I]];
      X2 := PX[EV1[I]];
      Y2 := PY[EV1[I]];
      Line(X1, Y1, X2, Y2);
      OldX1[NewCnt] := X1;
      OldY1[NewCnt] := Y1;
      OldX2[NewCnt] := X2;
      OldY2[NewCnt] := Y2;
      Inc(NewCnt);
    end;
  end;
  OldCnt := NewCnt;
end;

var
  Ch: Char;
  Model, FrameCnt: Integer;
  Running: Boolean;
begin
  OpenGraph(320, 240, 16);
  CenterX := (GetMaxX + 1) div 2;
  CenterY := (GetMaxY + 1) div 2;
  Border(0);
  TextBackground(Black);
  ClrScr;

  Model := 0;
  LoadModel(Model);
  OldCnt := 0;
  Ax := 20;
  Ay := 0;
  Az := 0;
  FrameCnt := 0;
  Running := True;

  while Running do
  begin
    BuildMatrix(Ax, Ay, Az);
    ProjectShip;
    RenderShip;
    Ax := (Ax + 2) and 255;
    Ay := (Ay + 3) and 255;
    Az := (Az + 1) and 255;
    Inc(FrameCnt);
    if FrameCnt >= 180 then
    begin
      FrameCnt := 0;
      Model := (Model + 1) mod NumModels;
      LoadModel(Model);
    end;
    if KeyPressed then
    begin
      Ch := ReadKey;
      if (Ch = ' ') or (Ch = #13) then
      begin
        FrameCnt := 0;
        Model := (Model + 1) mod NumModels;
        LoadModel(Model);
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
