program Boing;

{$A+,U-}

const
  AtanLut: array[0..16] of Byte = (
    0, 1, 2, 3, 4, 5, 5, 6, 7, 8, 9, 9, 10, 10, 11, 12, 12
  );

var
  ILatBuf: array[0..4095] of Byte;
  ILonBuf: array[0..4095] of Byte;
  SprBuf: array[0..4095] of Byte;
  TileBuf: array[0..4095] of Byte;
  BallPal: array[0..1] of Byte;
  ShadowPal: array[0..0] of Byte;
  TileW, TileH, BallCols, BallRows, BallTiles: Integer;
  ShadCols, ShadRows, ShadTiles, ShadSkipX: Integer;
  MaxFrames, NumFrames, LonStep, ShadSprBase, BallSprBase: Integer;

procedure DrawLine(X1, Y1, X2, Y2: Integer);
begin
  Plot(X1, Y1);
  Draw(X2 - X1, Y2 - Y1);
end;

procedure DrawGridBg;
begin
  TextBackground(7);
  ClrScr;
end;

procedure DrawHStep(Py: Integer);
var
  Idx, YBot, Dy, Y: Integer;
begin
  if (Py and 3) <> 0 then Exit;
  SetColor(Magenta);
  Idx := Py shr 2;
  YBot := GraphHeight - 24;
  Dy := (YBot - 16) div 10;
  if Idx < 11 then
  begin
    Y := 16 + Idx * Dy;
    DrawLine(40, Y, 280, Y);
  end
  else if Idx = 11 then
  begin
    DrawLine(30, YBot + 3, 290, YBot + 3);
    DrawLine(18, YBot + 7, 302, YBot + 7);
    DrawLine(4, YBot + 12, 316, YBot + 12);
  end;
end;

procedure DrawGridStep(Step: Integer);
var
  YBot, X: Integer;
begin
  SetColor(Magenta);
  YBot := GraphHeight - 24;
  X := 40 + Step * 40;
  if X <= 280 then
  begin
    DrawLine(X, 16, X, YBot);
    DrawLine(X, YBot, 160 + ((X - 160) * 13) div 10, YBot + 12);
    Inc(X, 20);
    if X <= 280 then
    begin
      DrawLine(X, 16, X, YBot);
      DrawLine(X, YBot, 160 + ((X - 160) * 13) div 10, YBot + 12);
    end;
  end;
end;

function ISqrt(N: Integer): Integer;
var
  Res, Bit: Integer;
begin
  if N <= 0 then
  begin
    ISqrt := 0;
    Exit;
  end;
  Res := 0;
  Bit := 16384;
  while Bit > N do
    Bit := Bit shr 2;
  while Bit <> 0 do
  begin
    if N >= Res + Bit then
    begin
      N := N - (Res + Bit);
      Res := (Res shr 1) + Bit;
    end
    else
      Res := Res shr 1;
    Bit := Bit shr 2;
  end;
  ISqrt := Res;
end;

function IAtanHalf(Y, X: Integer): Integer;
var
  Ay, A: Integer;
begin
  if Y < 0 then Ay := -Y else Ay := Y;
  if (X = 0) and (Ay = 0) then
  begin
    IAtanHalf := 0;
    Exit;
  end;
  if Ay <= X then
    A := AtanLut[(Ay shl 4) div X]
  else
    A := 24 - AtanLut[(X shl 4) div Ay];
  if Y < 0 then
    IAtanHalf := -A
  else
    IAtanHalf := A;
end;

procedure PrecomputeSphere;
var
  Idx, Py, Px, Fy, Fx, R2, Fz, Tx, Ty, Ryz: Integer;
begin
  Idx := 0;
  for Py := 0 to 63 do
  begin
    Fy := Py - 32;
    for Px := 0 to 63 do
    begin
      Fx := Px - 32;
      R2 := Fx * Fx + Fy * Fy;
      if R2 >= 1024 then
      begin
        ILatBuf[Idx] := 255;
        ILonBuf[Idx] := 0;
      end
      else
      begin
        Fz := ISqrt((1024 - R2) shl 4);
        Tx := ((Fx * 24 - Fy * 7) shl 2) div 25;
        Ty := ((Fx * 7 + Fy * 24) shl 2) div 25;
        Ryz := ISqrt(16384 - Ty * Ty);
        ILatBuf[Idx] := ((IAtanHalf(Ty, Ryz) + 24) * 6) div 49;
        ILonBuf[Idx] := IAtanHalf(Tx, Fz) + 24;
      end;
      Inc(Idx);
    end;
    DrawHStep(Py);
  end;
end;

function UploadTile(ImgId, SrcX, SrcY: Integer; UseBallPal: Boolean): Boolean;
var
  R, C, SIdx, DIdx: Integer;
begin
  DIdx := 0;
  for R := 0 to TileH - 1 do
  begin
    if SrcY + R < 64 then
      SIdx := (SrcY + R) * 64 + SrcX
    else
      SIdx := -1;
    for C := 0 to TileW - 1 do
    begin
      if (SIdx >= 0) and (SrcX + C < 64) then
        TileBuf[DIdx] := SprBuf[SIdx + C]
      else
        TileBuf[DIdx] := 0;
      Inc(DIdx);
    end;
  end;
  if UseBallPal then
    UploadTile := DefineSprite(ImgId, TileW, TileH, TileBuf, BallPal, 2)
  else
    UploadTile := DefineSprite(ImgId, TileW, TileH, TileBuf, ShadowPal, 1);
end;

procedure UploadBallFrame(Frame: Integer);
var
  Idx, ILat, ILon, R, C, ImgId: Integer;
  Ok: Boolean;
begin
  for Idx := 0 to 4095 do
  begin
    ILat := ILatBuf[Idx];
    if ILat = 255 then
      SprBuf[Idx] := 0
    else
    begin
      ILon := (ILonBuf[Idx] + Frame * LonStep) shr 3;
      if ((ILat + ILon) and 1) = 0 then
        SprBuf[Idx] := 2
      else
        SprBuf[Idx] := 1;
    end;
  end;
  ImgId := ShadTiles + Frame * BallTiles;
  Ok := True;
  for R := 0 to BallRows - 1 do
    for C := 0 to BallCols - 1 do
    begin
      if not UploadTile(ImgId, C * TileW, R * TileH, True) then
        Ok := False;
      Inc(ImgId);
    end;
  if Ok then
    Inc(NumFrames);
end;

procedure UploadShadow;
var
  Idx, Py, Px, Y, X, R, C: Integer;
begin
  Idx := 0;
  for Py := 0 to 63 do
  begin
    Y := Py - 32;
    for Px := 0 to 63 do
    begin
      X := Px - 32;
      if (X * X + Y * Y >= 1024) or (((Px + Py) and 1) <> 0) then
        SprBuf[Idx] := 0
      else
        SprBuf[Idx] := 1;
      Inc(Idx);
    end;
  end;
  Idx := 0;
  for R := 0 to ShadRows - 1 do
    for C := 0 to ShadCols - 1 do
    begin
      if UploadTile(Idx, ShadSkipX + C * TileW, R * TileH, False) then
        SetSprite(ShadSprBase + Idx, Idx);
      Inc(Idx);
    end;
end;

procedure SetupSprites;
var
  F: Integer;
begin
  NumFrames := 0;
  BallPal[0] := White;
  BallPal[1] := Red;
  ShadowPal[0] := Black;
  PrecomputeSphere;
  UploadShadow;
  DrawGridStep(0);
  for F := 0 to MaxFrames - 1 do
  begin
    UploadBallFrame(F);
    DrawGridStep(F + 1);
  end;
end;

procedure MoveGrid(BaseSpr, BaseX, BaseY, Cols, Rows: Integer);
var
  R, C, Spr: Integer;
begin
  Spr := BaseSpr;
  for R := 0 to Rows - 1 do
    for C := 0 to Cols - 1 do
    begin
      MoveSprite(Spr, BaseX + C * TileW, BaseY + R * TileH);
      Inc(Spr);
    end;
end;

procedure ShowGrid(BaseSpr, Count: Integer; Visible: Boolean);
var
  I: Integer;
begin
  for I := 0 to Count - 1 do
    ShowSprite(BaseSpr + I, Visible);
end;

procedure SetBallFrame(Frame: Integer);
var
  I, BaseImg: Integer;
begin
  BaseImg := ShadTiles + Frame * BallTiles;
  for I := 0 to BallTiles - 1 do
    SetSprite(BallSprBase + I, BaseImg + I);
end;

var
  X, Y8, Vx, Vy, Tick, F, Floor8: Integer;
begin
  if (SpriteMaxWidth <= 0) or (SpriteMaxHeight <= 0) then
  begin
    WriteLn('No hardware sprite support');
    Halt;
  end;

  if SpriteMaxWidth < 64 then TileW := SpriteMaxWidth else TileW := 64;
  if SpriteMaxHeight < 64 then TileH := SpriteMaxHeight else TileH := 64;

  BallCols := (64 + TileW - 1) div TileW;
  BallRows := (64 + TileH - 1) div TileH;
  BallTiles := BallCols * BallRows;

  ShadCols := (42 + TileW - 1) div TileW;
  ShadRows := BallRows;
  ShadTiles := ShadCols * ShadRows;
  ShadSkipX := 64 - ShadCols * TileW;

  MaxFrames := (SpriteImgCount - ShadTiles) div BallTiles;
  if MaxFrames > 8 then MaxFrames := 8;

  if (SpriteCount < BallTiles + ShadTiles) or (MaxFrames < 1) then
  begin
    WriteLn('Insufficient sprite count/images');
    Halt;
  end;

  LonStep := 16 div MaxFrames;
  BallSprBase := 0;
  ShadSprBase := BallTiles;
  SetGraphMode(2);
  DrawGridBg;
  SetupSprites;

  X := 40;
  Y8 := 400;
  Vx := 1;
  Vy := 0;
  Tick := 0;
  F := 0;
  SetBallFrame(F);
  MoveGrid(ShadSprBase, X + 10 + ShadSkipX, (Y8 shr 4) - 2, ShadCols, ShadRows);
  MoveGrid(BallSprBase, X, Y8 shr 4, BallCols, BallRows);
  ShowGrid(ShadSprBase, ShadTiles, True);
  ShowGrid(BallSprBase, BallTiles, True);

  Floor8 := (GraphHeight - 76) shl 4;
  while not KeyPressed do
  begin
    Inc(X, Vx);
    if X < 30 then
    begin
      X := 30;
      Vx := 1;
      SfxPlay(0, 180, 10, 2, 60);
    end;
    if X > 216 then
    begin
      X := 216;
      Vx := -1;
      SfxPlay(0, 180, 10, 2, 60);
    end;
    Inc(Vy);
    Inc(Y8, Vy);
    if Y8 >= Floor8 then
    begin
      Y8 := Floor8;
      Vy := -54;
      SfxPlay(0, 120, 14, 2, 110);
    end;
    if (Tick and 1) = 0 then
    begin
      if Vx > 0 then
      begin
        if F = 0 then F := NumFrames - 1 else Dec(F);
      end
      else
      begin
        if F >= NumFrames - 1 then F := 0 else Inc(F);
      end;
      SetBallFrame(F);
    end;
    MoveGrid(ShadSprBase, X + 10 + ShadSkipX, (Y8 shr 4) - 2, ShadCols, ShadRows);
    MoveGrid(BallSprBase, X, Y8 shr 4, BallCols, BallRows);
    WaitVSync;
    SfxTick;
    Inc(Tick);
  end;

  SfxStop(0);
  ShowGrid(ShadSprBase, ShadTiles, False);
  ShowGrid(BallSprBase, BallTiles, False);
  SetGraphMode(0);
end.
