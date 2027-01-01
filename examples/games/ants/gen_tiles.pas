// ****************************************************************************
//
//  gen_tiles.pas - Offline tile generator for ANTS (PASTA/84)
//
//  Reads hand-drawn 12-frame art.tga (editable in tela) and writes
//  tiles.tga (40 RLE-compressed 8x8 frames in 3 blocks: 20 hires ants,
//  11 lores map tiles, 9 base liquid/speckle frames).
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
  SrcBuf : array[0..4095] of Byte;
  Pal    : array[0..47] of Byte;
  Art    : array[0..11] of TTileBuf;
  OutPx  : array[0..39] of TTileBuf;
  RleBuf : array[0..3583] of Byte;
  RleLen : Integer;
  Prefix : String;

procedure PutRleByte(B: Byte);
begin
  RleBuf[RleLen] := B;
  RleLen := RleLen + 1;
end;

procedure EncodeRle;
var
  F, Y, X, Run, RawSt, RawCnt: Integer;
  RowOff: Integer;
  B: Byte;
begin
  RleLen := 0;
  for F := 0 to OUT_FRAMES - 1 do
    for Y := 0 to 7 do
    begin
      RowOff := Y shl 3;
      X := 0;
      while X < 8 do
      begin
        B := OutPx[F][RowOff + X];
        Run := 1;
        while (X + Run < 8) and (OutPx[F][RowOff + X + Run] = B) do
          Run := Run + 1;
        if Run >= 2 then
        begin
          PutRleByte(Byte($80 or (Run - 1)));
          PutRleByte(B);
          X := X + Run;
        end
        else
        begin
          RawSt := X;
          RawCnt := 0;
          while X < 8 do
          begin
            if (X + 1 < 8) and (OutPx[F][RowOff + X + 1] = OutPx[F][RowOff + X]) then
              Break;
            X := X + 1;
            RawCnt := RawCnt + 1;
          end;
          PutRleByte(Byte(RawCnt - 1));
          while RawCnt > 0 do
          begin
            PutRleByte(OutPx[F][RowOff + RawSt]);
            RawSt := RawSt + 1;
            RawCnt := RawCnt - 1;
          end;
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

procedure WriteTilesTga(const Path: String);
var
  F: File;
  Hdr: array[0..71] of Byte;
  TotalH, TotalPx, Actual, I: Integer;
  UseRle: Boolean;
begin
  TotalH := OUT_FRAMES * 8;
  TotalPx := OUT_FRAMES * 64;
  EncodeRle;
  UseRle := RleLen < TotalPx;

  FillChar(Hdr, SizeOf(Hdr), 0);
  Hdr[0] := 6;
  Hdr[1] := 1;
  if UseRle then Hdr[2] := 9 else Hdr[2] := 1;
  Hdr[5] := 16;
  Hdr[7] := 24;
  Hdr[12] := 8;
  Hdr[14] := Byte(TotalH and 255);
  Hdr[15] := Byte(TotalH shr 8);
  Hdr[16] := 8;
  Hdr[17] := $20;

  // TELA multi-frame ID tag
  Hdr[18] := Ord('T');
  Hdr[19] := Ord('E');
  Hdr[20] := Ord('L');
  Hdr[21] := Ord('A');
  Hdr[22] := Byte(OUT_FRAMES and 255);
  Hdr[23] := Byte(OUT_FRAMES shr 8);

  // 16-entry 24-bit BGR colormap
  for I := 0 to 15 do
  begin
    Hdr[24 + I * 3]     := Pal[I * 3 + 2];
    Hdr[24 + I * 3 + 1] := Pal[I * 3 + 1];
    Hdr[24 + I * 3 + 2] := Pal[I * 3];
  end;

  Assign(F, Path);
  Rewrite(F, 1);
  BlockWrite(F, Hdr, 72, Actual);
  if UseRle then
    BlockWrite(F, RleBuf, RleLen, Actual)
  else
    BlockWrite(F, OutPx, TotalPx, Actual);
  Close(F);

  if UseRle then
    WriteLn('Wrote ', Path, ' (', OUT_FRAMES, ' frames, RLE, ', 72 + RleLen, ' bytes)')
  else
    WriteLn('Wrote ', Path, ' (', OUT_FRAMES, ' frames, raw, ', 72 + TotalPx, ' bytes)');
end;

var
  F: File;
  NRead, I: Integer;
begin
  if ParamCount >= 1 then
  begin
    Prefix := ParamStr(1);
    if (Length(Prefix) > 0) and (Prefix[Length(Prefix)] <> '/') then
      Prefix := Prefix + '/';
  end
  else
    Prefix := '';

  {$I-}
  Assign(F, Prefix + 'art.tga');
  Reset(F, 1);
  {$I+}
  if IOResult <> 0 then
  begin
    WriteLn('Error: cannot open ', Prefix, 'art.tga');
    Halt(1);
  end;
  BlockRead(F, SrcBuf, SizeOf(SrcBuf), NRead);
  Close(F);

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

  WriteTilesTga(Prefix + 'tiles.tga');
end.
