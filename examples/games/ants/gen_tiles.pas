// ****************************************************************************
//
//  gen_tiles.pas - Offline asset packer for ANTS (PASTA/84)
//
//  Reads hand-drawn tela TGAs (art.tga, level.tga) and writes compact 4-bpp
//  RLE binary packs for {$incbin}:
//    tiles.bin  : 48-byte RGB palette + 40 packed 8x8 frames (20 hires ants,
//                 11 lores map tiles, 9 base liquid/speckle frames)
//    levels.bin : 1-byte level count + N packed 30x22 level frames
//
//  4-bpp RLE packet format (stream of nibbles 0..15):
//    H >= $80 : repeat next byte (0..15) (H and $7F) + 1 times
//    H <  $80 : next (H + 1) bytes each carry 2 nibbles (hi shl 4 or lo)
//
//  Usage: gen_tiles [dir]   (defaults to current directory)
//
// ****************************************************************************
program GenTiles;

{$I tga.pas}
{$I pix8.pas}

type
  TTileBuf = array[0..63] of Byte;
  TLut16   = array[0..15] of Byte;

const
  SRC_FRAMES   = 12;
  OUT_FRAMES   = 40;
  LIQ_BODY_IDX = 8;

  // Idle ant recolor LUT (yellow body 9 -> red 4)
  IdleAntLut: TLut16 = (0, 1, 2, 3, 4, 5, 6, 7, 8, 4, 10, 11, 12, 13, 14, 15);

  // Two falling drop masks (droplet for amt 1..2, stream for amt 3..4)
  DropMasks: array[0..15] of Byte = (
    $00, $18, $3C, $7E, $7E, $3C, $18, $00,
    $3C, $7E, $7E, $7E, $7E, $7E, $7E, $3C
  );

var
  SrcBuf : array[0..8191] of Byte;
  Pal    : array[0..47] of Byte;
  Art    : array[0..11] of TTileBuf;
  OutPx  : array[0..39] of TTileBuf;
  LvBuf  : array[0..767] of Byte;
  PackBuf: array[0..4095] of Byte;
  PackLen: Integer;
  Prefix : String;

procedure PutPackByte(B: Byte);
begin
  PackBuf[PackLen] := B;
  PackLen := PackLen + 1;
end;

procedure Pack4Rle(Len: Integer);
var
  I, Run, Start, Pairs, P, R: Integer;
  V: Byte;
begin
  I := 0;
  while I < Len do
  begin
    V := LvBuf[I] and 15;
    Run := 1;
    while (I + Run < Len) and ((LvBuf[I + Run] and 15) = V) and (Run < 128) do
      Run := Run + 1;
    if Run >= 4 then
    begin
      PutPackByte(Byte($80 or (Run - 1)));
      PutPackByte(V);
      I := I + Run;
    end
    else
    begin
      Start := I;
      Pairs := 0;
      while (I + 1 < Len) and (Pairs < 128) do
      begin
        V := LvBuf[I] and 15;
        R := 1;
        while (I + R < Len) and ((LvBuf[I + R] and 15) = V) and (R < 6) do
          R := R + 1;
        if (R >= 6) or ((R >= 4) and (I + R = Len)) then
          Break;
        I := I + 2;
        Pairs := Pairs + 1;
      end;
      if Pairs > 0 then
      begin
        PutPackByte(Byte(Pairs - 1));
        for P := 0 to Pairs - 1 do
          PutPackByte(Byte(((LvBuf[Start + (P shl 1)] and 15) shl 4) or
                           (LvBuf[Start + (P shl 1) + 1] and 15)));
      end
      else
      begin
        PutPackByte($80);
        PutPackByte(LvBuf[I] and 15);
        I := I + 1;
      end;
    end;
  end;
end;

procedure BuildLiquidFrames(BaseOut: Integer; const Src: TTileBuf);
var
  Full, Tmp: TTileBuf;
  I, Lvl, Rows, Pad, Y, X, O, Sh, DX: Integer;
  MB, C: Byte;
begin
  for O := 0 to 63 do
  begin
    C := Src[O];
    if C = 0 then C := LIQ_BODY_IDX;
    Full[O] := C;
  end;

  // 3 partial settled depths (2, 4, 6 rows with wavy row-0 from Src)
  for Lvl := 0 to 2 do
  begin
    Rows := (Lvl + 1) shl 1;
    Pad := 8 - Rows;
    FillChar(Tmp, Pad shl 3, 0);
    Move(Src[0], Tmp[Pad shl 3], Rows shl 3);
    Move(Tmp, OutPx[BaseOut + Lvl], 64);
  end;

  // 2 falling drops (small droplet, thick stream)
  for I := 0 to 1 do
  begin
    for Y := 0 to 7 do
    begin
      MB := DropMasks[(I shl 3) + Y];
      for X := 0 to 7 do
      begin
        O := (Y shl 3) + X;
        if (MB and $80) <> 0 then Tmp[O] := Full[O] else Tmp[O] := 0;
        MB := MB shl 1;
      end;
    end;
    Move(Tmp, OutPx[BaseOut + 3 + I], 64);
  end;

  // 4 full shimmer/speckle frames (counter-rolled even/odd rows by 0, 2, 4, 6 px)
  for Lvl := 0 to 3 do
  begin
    Move(Full, Tmp, 64);
    if Lvl > 0 then
    begin
      Sh := Lvl shl 1;
      for Y := 0 to 7 do
      begin
        if (Y and 1) = 0 then DX := -Sh else DX := Sh;
        Pix8Roll(Tmp[Y shl 3], 8, 1, DX, 0);
      end;
    end;
    Move(Tmp, OutPx[BaseOut + 5 + Lvl], 64);
  end;
end;

procedure BuildAntFrames(BaseOut: Integer; const Up0, Up1: TTileBuf);
var
  UpTr, UpLd, Idle0, Tmp: TTileBuf;
  D: Integer;
begin
  FillChar(UpTr, 64, 0);
  Move(Up1[32], UpTr[0], 32);
  FillChar(UpLd, 64, 0);
  Move(Up1[0], UpLd[32], 32);
  Move(Up0, Idle0, 64);
  Pix8Remap(Idle0, 64, IdleAntLut);

  // Contiguous by phase: +0..7 active stride, +8..15 half-step, +16..19 idle
  for D := 0 to 3 do
  begin
    Move(Up0, Tmp, 64);
    if D > 0 then Pix8Transform(Tmp, 8, 8, D);
    Move(Tmp, OutPx[BaseOut + (D shl 1)], 64);

    Move(Up1, Tmp, 64);
    if D > 0 then Pix8Transform(Tmp, 8, 8, D);
    Move(Tmp, OutPx[BaseOut + (D shl 1) + 1], 64);

    Move(UpTr, Tmp, 64);
    if D > 0 then Pix8Transform(Tmp, 8, 8, D);
    Move(Tmp, OutPx[BaseOut + 8 + (D shl 1)], 64);

    Move(UpLd, Tmp, 64);
    if D > 0 then Pix8Transform(Tmp, 8, 8, D);
    Move(Tmp, OutPx[BaseOut + 8 + (D shl 1) + 1], 64);

    Move(Idle0, Tmp, 64);
    if D > 0 then Pix8Transform(Tmp, 8, 8, D);
    Move(Tmp, OutPx[BaseOut + 16 + D], 64);
  end;
end;

procedure LoadFileOrDie(const Path: String);
var
  F: File;
  NRead: Integer;
begin
  {$I-}
  Assign(F, Path);
  Reset(F, 1);
  {$I+}
  if IOResult <> 0 then
  begin
    WriteLn('Error: cannot open ', Path);
    Halt(1);
  end;
  BlockRead(F, SrcBuf, SizeOf(SrcBuf), NRead);
  Close(F);
end;

procedure WritePackFile(const Path: String; Frames: Integer);
var
  F: File;
  Actual: Integer;
begin
  Assign(F, Path);
  Rewrite(F, 1);
  BlockWrite(F, PackBuf, PackLen, Actual);
  Close(F);
  WriteLn('Wrote ', Path, ' (', Frames, ' frames, ', PackLen, ' bytes)');
end;

procedure PackTiles;
var
  I: Integer;
begin
  LoadFileOrDie(Prefix + 'art.tga');
  if (not TgaOpen(SrcBuf)) or (TgaWidth <> 8) or (TgaHeight <> 8) or
     (TgaFrames < SRC_FRAMES) or (TgaColors <> 16) then
  begin
    WriteLn('Error: invalid art.tga (need 8x8 x 12 frames, 16 colors)');
    Halt(1);
  end;

  TgaPal(Pal);
  for I := 0 to SRC_FRAMES - 1 do
    TgaRead(Art[I]);

  // Block 1 (0..19): 20 hires ant frames (8 active, 8 half-step, 4 idle)
  BuildAntFrames(0, Art[5], Art[6]);

  // Block 2 (20..30): 11 lores map frames (Boulder, Sugar, ExitClosed, ExitOpen, 3x Blast, 4x Rock)
  for I := 0 to 3 do
    Move(Art[I], OutPx[20 + I], 64);
  for I := 0 to 2 do
    Move(Art[4], OutPx[24 + I], 64);
  for I := 0 to 3 do
    Move(Art[7 + I], OutPx[27 + I], 64);

  // Block 3 (31..39): 9 base liquid/speckle frames
  BuildLiquidFrames(31, Art[11]);

  PackLen := 0;
  for I := 0 to 47 do
    PutPackByte(Pal[I]);
  for I := 0 to OUT_FRAMES - 1 do
  begin
    Move(OutPx[I], LvBuf, 64);
    Pack4Rle(64);
  end;

  WritePackFile(Prefix + 'tiles.bin', OUT_FRAMES);
end;

procedure PackLevels;
var
  I, NF, FramePx: Integer;
begin
  LoadFileOrDie(Prefix + 'level.tga');
  if (not TgaOpen(SrcBuf)) or (TgaWidth <> 30) or (TgaHeight <> 22) or
     (TgaFrames < 1) or (TgaColors > 16) then
  begin
    WriteLn('Error: invalid level.tga (need 30x22, <=16 colors)');
    Halt(1);
  end;

  NF := TgaFrames;
  FramePx := TgaWidth * TgaHeight;
  PackLen := 0;
  PutPackByte(Byte(NF));
  for I := 0 to NF - 1 do
  begin
    TgaRead(LvBuf);
    Pack4Rle(FramePx);
  end;

  WritePackFile(Prefix + 'levels.bin', NF);
end;

begin
  if ParamCount >= 1 then
  begin
    Prefix := ParamStr(1);
    if (Length(Prefix) > 0) and (Prefix[Length(Prefix)] <> '/') then
      Prefix := Prefix + '/';
  end
  else
    Prefix := '';

  PackTiles;
  PackLevels;
end.
