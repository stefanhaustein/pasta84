// ****************************************************************************
//
//  gen_tiles.pas - Offline asset packer for ANTS (PASTA/84)
//
//  Reads hand-drawn tela TGAs (art.tga, level.tga) and writes compact 4-bpp
//  RLE binary packs for {$incbin}:
//    tiles.bin  : 48-byte RGB palette + 44 packed 8x8 frames (20 hires ants,
//                 15 lores map tiles, 9 generated liquid/speckle frames)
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

{$B-}
{$I tga.pas}
{$I pix8.pas}

type
  TTileBuf = array[0..63] of Byte;
  TLut16   = array[0..15] of Byte;

const
  SRC_FRAMES   = 11;
  OUT_FRAMES   = 44;
  LIQ_BODY_IDX = 8;
  LIQ_SPECK_A  = 5;
  LIQ_SPECK_B  = 14;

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
  Art    : array[0..10] of TTileBuf;
  OutPx  : array[0..43] of TTileBuf;
  LvBuf  : array[0..767] of Byte;
  PackBuf: array[0..4095] of Byte;
  PackLen: Integer;
  gRng   : Integer;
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

function NextRng: Integer;
begin
  gRng := gRng xor (gRng shl 7);
  gRng := gRng xor ((gRng and $FFFF) shr 9);
  gRng := gRng xor (gRng shl 8);
  gRng := gRng and $FFFF;
  NextRng := gRng;
end;

procedure GenSpeckleTile(var Dst: TTileBuf);
var
  Placed, Tries, X, Y, DX, DY, NX, NY: Integer;
  Ok: Boolean;
begin
  FillChar(Dst, 64, LIQ_BODY_IDX);
  Placed := 0;
  Tries := 0;
  while (Placed < 12) and (Tries < 256) do
  begin
    Tries := Tries + 1;
    X := NextRng and 7;
    Y := (gRng shr 3) and 7;
    Ok := True;
    for DY := -1 to 1 do
      for DX := -1 to 1 do
      begin
        NX := (X + DX) and 7;
        NY := (Y + DY) and 7;
        if Dst[(NY shl 3) + NX] <> LIQ_BODY_IDX then
          Ok := False;
      end;
    if Ok then
    begin
      if (Placed and 1) = 0 then
        Dst[(Y shl 3) + X] := LIQ_SPECK_A
      else
        Dst[(Y shl 3) + X] := LIQ_SPECK_B;
      Placed := Placed + 1;
    end;
  end;
end;

procedure GenObsidianTile(var Dst: TTileBuf);
var
  X, Y, P, R: Integer;
  C: Byte;
begin
  // Steep ~63 deg (2:1) fractured volcanic obsidian strata, seamless across 8x8 edges
  for Y := 0 to 7 do
    for X := 0 to 7 do
    begin
      P := ((X shl 1) - Y) and 7;
      R := NextRng;
      if P = 0 then
      begin
        if (R and 7) < 5 then
          C := 1     // mid-grey glassy ridge gleam (also survives Spectrum ULA)
        else if (R and 3) <> 0 then
          C := 10    // dark charcoal fracture
        else
          C := 0;
      end
      else if (P = 1) or (P = 7) then
      begin
        if (P = 1) and ((R and 7) < 2) then
          C := 1     // jagged edge glint
        else if (R and 3) < 3 then
          C := 10    // charcoal bevel flank
        else
          C := 0;
      end
      else if (P = 2) or (P = 6) then
      begin
        if (R and 3) = 0 then
          C := 10
        else
          C := 0;
      end
      else
      begin
        if (R and 7) = 0 then
          C := 10
        else
          C := 0;
      end;
      Dst[(Y shl 3) + X] := C;
    end;
end;

procedure BuildObsidianFrames(BaseOut: Integer);
var
  V: Integer;
begin
  gRng := $6C29;
  for V := 0 to 3 do
    GenObsidianTile(OutPx[BaseOut + V]);
end;

procedure BuildLiquidFrames(BaseOut: Integer);
var
  Tmp: TTileBuf;
  I, Lvl, Rows, Pad, Y, X, O: Integer;
  MB: Byte;
begin
  // 4 independent full shimmer/speckle frames (no 8-adjacent flecks)
  gRng := $3B71;
  for Lvl := 0 to 3 do
    GenSpeckleTile(OutPx[BaseOut + 5 + Lvl]);

  // 3 partial settled depths (2, 4, 6 rows with wavy top edge)
  for Lvl := 0 to 2 do
  begin
    Rows := (Lvl + 1) shl 1;
    Pad := 8 - Rows;
    FillChar(Tmp, Pad shl 3, 0);
    Move(OutPx[BaseOut + 5][0], Tmp[Pad shl 3], Rows shl 3);
    Tmp[(Pad shl 3) + 2] := 0;
    Tmp[(Pad shl 3) + 3] := 0;
    Tmp[(Pad shl 3) + 6] := 0;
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
        if (MB and $80) <> 0 then Tmp[O] := OutPx[BaseOut + 5][O] else Tmp[O] := 0;
        MB := MB shl 1;
      end;
    end;
    Move(Tmp, OutPx[BaseOut + 3 + I], 64);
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
    WriteLn('Error: invalid art.tga (need 8x8 x 11 frames, 16 colors)');
    Halt(1);
  end;

  TgaPal(Pal);
  for I := 0 to SRC_FRAMES - 1 do
    TgaRead(Art[I]);

  // Block 1 (0..19): 20 hires ant frames (8 active, 8 half-step, 4 idle)
  BuildAntFrames(0, Art[5], Art[6]);

  // Block 2 (20..34): 15 lores map frames (Boulder, Sugar, ExitClosed, ExitOpen, 3x Blast, 4x Rock, 4x Obsidian)
  for I := 0 to 3 do
    Move(Art[I], OutPx[20 + I], 64);
  for I := 0 to 2 do
    Move(Art[4], OutPx[24 + I], 64);
  for I := 0 to 3 do
    Move(Art[7 + I], OutPx[27 + I], 64);
  BuildObsidianFrames(31);

  // Block 3 (35..43): 9 generated liquid/speckle frames
  BuildLiquidFrames(35);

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
