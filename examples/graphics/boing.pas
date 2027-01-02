program Boing;

{$A+,B-,U-}
{$i graph.pas}
{$i sprites.pas}
{$i sound.pas}

const
  AtanLut: array[0..16] of Byte = (
    0, 1, 2, 3, 4, 5, 5, 6, 7, 8, 9, 9, 10, 10, 11, 12, 12
  );

var
  ILatBuf: array[0..4095] of Byte;
  ILonBuf: array[0..4095] of Byte;
  SprBuf: array[0..4095] of Byte;
  TileBuf: array[0..4095] of Byte;
  BallPal: array[0..5] of Byte;
  ShadowPal: array[0..2] of Byte;
  TileW, TileH, BallCols, BallRows, BallTiles: Integer;
  ShadCols, ShadRows, ShadTiles, ShadSkipX: Integer;
  MaxFrames, NumFrames, ShadSprBase, BallSprBase: Integer;
  Margin, GridRight, HalfW, BallSize, BallLeft, BallRight: Integer;
  GridCol, BgCol: Integer;

procedure DrawGridBg;
begin
  BgCol := RGBToColor(170, 170, 170);
  GridCol := RGBToColor(170, 0, 170);
  TextBackground(BgCol);
  ClrScr;
end;

procedure DrawHStep(Py: Integer);
var
  Idx, YBot, Dy, Y, Ext: Integer;
begin
  if (Py and 3) <> 0 then Exit;
  SetColor(GridCol);
  Idx := Py shr 2;
  YBot := GetMaxY - 23;
  Dy := (YBot - 16) div 10;
  if Idx < 11 then
  begin
    Y := 16 + Idx * Dy;
    Line(Margin, Y, GridRight, Y);
  end
  else if Idx = 11 then
  begin
    Ext := Margin div 4;
    Line(Margin - Ext, YBot + 3, GridRight + Ext, YBot + 3);
    Ext := (Margin * 11) div 20;
    Line(Margin - Ext, YBot + 7, GridRight + Ext, YBot + 7);
    Ext := (Margin * 9) div 10;
    Line(Margin - Ext, YBot + 12, GridRight + Ext, YBot + 12);
  end;
end;

procedure DrawGridStep(Step: Integer);
var
  YBot, X, Sub: Integer;
begin
  SetColor(GridCol);
  YBot := GetMaxY - 23;
  X := Margin + Step * Margin;
  Sub := Margin shr 1;
  if X <= GridRight then
  begin
    Line(X, 16, X, YBot);
    Line(X, YBot, HalfW + ((X - HalfW) * 13) div 10, YBot + 12);
    Inc(X, Sub);
    if X <= GridRight then
    begin
      Line(X, 16, X, YBot);
      Line(X, YBot, HalfW + ((X - HalfW) * 13) div 10, YBot + 12);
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
  for Py := 0 to BallSize - 1 do
  begin
    Fy := ((Py * 64) div BallSize) - 32;
    Idx := Py * 64;
    for Px := 0 to BallSize - 1 do
    begin
      Fx := ((Px * 64) div BallSize) - 32;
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
    if SrcY + R < BallSize then
      SIdx := (SrcY + R) * 64 + SrcX
    else
      SIdx := -1;
    for C := 0 to TileW - 1 do
    begin
      if (SIdx >= 0) and (SrcX + C < BallSize) then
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
      ILon := (ILonBuf[Idx] + (Frame * 16) div MaxFrames) shr 3;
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
  for Py := 0 to BallSize - 1 do
  begin
    Y := ((Py * 64) div BallSize) - 32;
    Idx := Py * 64;
    for Px := 0 to BallSize - 1 do
    begin
      X := ((Px * 64) div BallSize) - 32;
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
  BallPal[0] := 255; BallPal[1] := 255; BallPal[2] := 255;
  BallPal[3] := 255; BallPal[4] := 0;   BallPal[5] := 0;
  ShadowPal[0] := 0; ShadowPal[1] := 0; ShadowPal[2] := 0;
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
  X, Y8, Vx, Vy, Tick, F, Floor8, ShadOffX: Integer;
begin
  if (SpriteMaxWidth <= 0) or (SpriteMaxHeight <= 0) then
  begin
    WriteLn('No hardware sprite support');
    Halt;
  end;

  OpenGraph(320, 240, 64);
  Margin := (GetMaxX + 1) div 8;
  HalfW := (GetMaxX + 1) div 2;
  GridRight := (GetMaxX + 1) - Margin;
  if GetMaxX + 1 < 320 then BallSize := 48 else BallSize := 64;
  BallLeft := Margin - 10;
  BallRight := GridRight - BallSize;
  ShadOffX := (BallSize * 10) div 64;

  if SpriteMaxWidth < BallSize then TileW := SpriteMaxWidth else TileW := BallSize;
  if SpriteMaxHeight < BallSize then TileH := SpriteMaxHeight else TileH := BallSize;

  BallCols := (BallSize + TileW - 1) div TileW;
  BallRows := (BallSize + TileH - 1) div TileH;
  BallTiles := BallCols * BallRows;

  ShadCols := ((BallSize * 42) div 64 + TileW - 1) div TileW;
  ShadRows := BallRows;
  ShadTiles := ShadCols * ShadRows;
  ShadSkipX := BallSize - ShadCols * TileW;

  MaxFrames := (SpriteImgCount - ShadTiles) div BallTiles;
  if MaxFrames > 8 then MaxFrames := 8;

  if (SpriteCount < BallTiles + ShadTiles) or (MaxFrames < 1) then
  begin
    CloseGraph;
    WriteLn('Insufficient sprite count/images');
    Halt;
  end;

  BallSprBase := 0;
  ShadSprBase := BallTiles;
  DrawGridBg;
  SetupSprites;

  X := Margin;
  Y8 := 400;
  Vx := 1;
  Vy := 0;
  Tick := 0;
  F := 0;
  SetBallFrame(F);
  MoveGrid(ShadSprBase, X + ShadOffX + ShadSkipX, (Y8 shr 4) - 2, ShadCols, ShadRows);
  MoveGrid(BallSprBase, X, Y8 shr 4, BallCols, BallRows);
  ShowGrid(ShadSprBase, ShadTiles, True);
  ShowGrid(BallSprBase, BallTiles, True);

  Floor8 := (GetMaxY + 1 - 12 - BallSize) shl 4;
  while not KeyPressed do
  begin
    Inc(X, Vx);
    if X < BallLeft then
    begin
      X := BallLeft;
      Vx := 1;
      SfxPlay(0, 180, 10, 2, 60);
    end;
    if X > BallRight then
    begin
      X := BallRight;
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
    WaitVSync;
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
    MoveGrid(ShadSprBase, X + ShadOffX + ShadSkipX, (Y8 shr 4) - 2, ShadCols, ShadRows);
    MoveGrid(BallSprBase, X, Y8 shr 4, BallCols, BallRows);
    Inc(Tick);
  end;

  SfxStop(0);
  ShowGrid(ShadSprBase, ShadTiles, False);
  ShowGrid(BallSprBase, BallTiles, False);
  CloseGraph;
end.
