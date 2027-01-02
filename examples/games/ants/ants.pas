// ****************************************************************************
//
//  ANTS - Subterranean tile puzzle MVP for PASTA/84 (IR4th)
//
//  Boulder Dash digging + falling-sand reactions (water, lava, acid, gas,
//  boulders) + switchable ant squad on a 32x24 logical / 30x22 visible grid.
//
// ****************************************************************************
program Ants;

{$B-}
{$I tiles.pas}
{$I joystick.pas}
{$I pix8.pas}
{$incbin TilesBin tiles.bin}
{$incbin LevelsBin levels.bin}

type
  TTileBuf = array[0..63] of Byte;
  TLut16   = array[0..15] of Byte;
  TByteArr = array[0..4095] of Byte;
  PByteArr = ^TByteArr;

const
  // Runtime tile slots (32..90 reserved for LoadTileFont)
  T_EMPTY         = 0;
  // Block 1: hires direct (20 ant frames from tiles.tga 0..19)
  T_HIRES_START   = 1;
  T_ANT_ACT_BASE  = 1;    // 1..8: active ant (4 dirs x 2 stride; slot 1 also HUD)
  T_ANT_STEP_BASE = 9;    // 9..16: active ant half-step (4 dirs x [tr, ld])
  T_ANT_IDLE_BASE = 17;   // 17..20: idle ant (4 dirs, red body)
  T_HIRES_END     = 20;
  // Block 2: lores direct (15 map frames from tiles.bin 20..34)
  T_LORES_START   = 96;
  T_BOULDER       = 96;
  T_SUGAR         = 97;
  T_EXIT_CLOSED   = 98;
  T_EXIT_OPEN     = 99;
  T_BLAST         = 100;  // 100..102: 3 blast frames (M_BLAST1..3)
  T_ROCK_VAR      = 103;  // 103..106: 4 rock variants
  T_OBSIDIAN_VAR  = 107;  // 107..110: 4 steep-fractured obsidian variants
  T_LORES_END     = 110;
  // Block 3: remapped from 9 generated liquid/speckle frames (tiles.bin 35..43)
  T_DIRT_VAR      = 112;  // 112..115: 4 dirt variants
  T_GAS_VAR       = 120;  // 120..123: 4 gas variants
  T_WATER_BASE    = 128;  // 128..139: +0..+2 partial, +4..+7 drops, +8..+11 full
  T_LAVA_BASE     = 144;  // 144..155
  T_ACID_BASE     = 160;  // 160..171

  MAP_W       = 32;
  MAP_H       = 24;
  VIS_W       = 30;
  VIS_H       = 22;
  MAP_MAX_IDX = 767;
  SCAN_LAST   = 734;
  BOT_ROW_OFF = 736;
  MAX_LEVEL   = 1;

  LevelNeedSugar: array[0..MAX_LEVEL] of Byte = (1, 1);
  LevelNeedAnts : array[0..MAX_LEVEL] of Byte = (1, 1);

  // Palette indices matching tiles.bin
  COL_BG      = 0;
  COL_WHITE   = 3;

  DIR_UP    = 0;
  DIR_RIGHT = 1;
  DIR_DOWN  = 2;
  DIR_LEFT  = 3;

  STEP_FRAMES  = 4;
  DEATH_FRAMES = 24;

  // Cell encoding: M = (Sub shl 4) or Kind, where Kind (0..15) matches level.tga palette
  M_EMPTY    = 0;
  M_LAVA     = 1;   // Sub 0..3 settled (amt 1..4), 4..7 falling (LIQ_FALL)
  M_ACID     = 2;
  M_DIRT     = 3;   // Sub 0..3 visual variants
  M_WATER    = 4;
  M_GAS      = 5;   // Sub 0..3 shimmer variants
  M_BOULDER  = 6;
  M_ROCK     = 7;   // Sub 0..3 visual variants
  M_OBSIDIAN = 8;   // Sub 0..3 visual variants (also invisible perimeter)
  M_BLAST    = 9;   // Sub 0..2 = M_BLAST1..3
  M_EXIT     = 10;  // Sub 0 = closed, Sub 1 = open (M_EXIT_OPEN)
  M_ANT      = 11;  // inactive ant in gMap (Sub = Dir 0..3); active ant is in gAntIdx
  M_SUGAR    = 15;

  LIQ_FULL    = $30; // Sub = 3 (4 units settled)
  LIQ_FALL    = $40; // Sub bit 2 (falling droplet/stream)
  F_MOVED     = $80; // bit 7: moved/spawned ahead of scan cursor this sweep
  M_BLAST1    = $09; // Sub = 0, Kind = M_BLAST
  M_BLAST2    = $19; // Sub = 1
  M_BLAST3    = $29; // Sub = 2
  M_EXIT_OPEN = $1A; // Sub = 1, Kind = M_EXIT

  // Per-material flags in MatFlags[0..15]
  MF_SOLID      = $01; // blocks ant movement
  MF_DEADLY     = $02; // kills ant on contact
  MF_LIQUID     = $04; // fluid (Sub bits 0..1 = amt-1, bit 2 = LIQ_FALL)
  MF_VARIANTS   = $08; // 4 visual variants randomized on level load
  MF_VISCOUS    = $10; // half-speed liquid, holds full depth on ledges
  MF_DIFFUSE    = $20; // random 1-step swap so shallow pools level flat
  MF_BLASTPROOF = $40; // immune to BlastCross

  // Per-material step dispatch in MatStepKind[0..15]
  SK_NONE   = 0;
  SK_GAS    = 1;
  SK_FALL   = 2;  // boulder / sugar
  SK_LIQUID = 3;
  SK_BLAST  = 4;

  // Directed contact outcomes in gReact[(MoverK shl 4) or TargetK]; R_MAT or Mat = transform
  R_BLOCK   = 0;
  R_MOVE    = 1;
  R_SWAP    = 2;
  R_CORRODE = 3;  // acid dissolves boulder (cost 2, randomized)
  R_ETCH    = 4;  // acid loosens rock -> boulder (cost 2, randomized)
  R_MAT     = $80;

  // Recolor LUTs for base liquid/speckle frames (body=8, speckA=5, speckB=14)
  LavaLut: TLut16 = (0, 1, 2, 3, 4,  9, 6, 7, 12, 9, 10, 11, 12, 13,  4, 15);
  AcidLut: TLut16 = (0, 1, 2, 3, 4, 13, 6, 7,  7, 9, 10, 11, 12, 13,  3, 15);
  DirtLut: TLut16 = (0, 1, 2, 3, 4, 11, 6, 7,  2, 9, 10, 11, 12, 13,  0, 15);
  GasLut: TLut16  = (0, 1, 2, 3, 4,  6, 6, 7,  0, 9, 10, 11, 12, 13,  0, 15);

  ST_PLAYING  = 0;
  ST_WON      = 1;
  ST_LOST     = 2;

  ACT_NONE    = 0;
  ACT_LEFT    = 1;
  ACT_RIGHT   = 2;
  ACT_UP      = 3;
  ACT_DOWN    = 4;
  ACT_SWITCH  = 5;
  ACT_RETRY   = 6;
  ACT_QUIT    = 7;
  ACT_NEXT    = 8;
  ACT_PREV    = 9;

  SIM_BUDGET  = 24;
  COST_STATIC = 1;
  COST_CHECK  = 3;
  COST_DRAW   = 6;

var
  gOriginX   : Integer;
  gOriginY   : Integer;
  gMapOX     : Integer;
  gMapOY     : Integer;
  gSideHud   : Boolean;
  gHasVSync  : Boolean;
  gHasJoy    : Boolean;
  gPrevJoy   : Integer;

  gMap       : array[0..MAP_MAX_IDX] of Byte;
  MatFlags   : array[0..15] of Byte;
  MatBaseTile: array[0..15] of Byte;
  MatStepKind: array[0..15] of Byte;
  gReact     : array[0..255] of Byte;

  gAliveAnts : Integer;
  gAntIdx    : Integer;
  gAntDir    : Integer;

  gStepTimer : Integer;
  gStepFrom  : Integer;
  gStepTo    : Integer;

  gDeathTimer   : Integer;
  gDeathIdx     : Integer;
  gDeathAntTile : Integer;

  gLvPtr     : PByteArr;
  gNumLevels : Integer;
  gCurLevel  : Integer;
  gSugar     : Integer;
  gNeedSugar : Integer;
  gSavedAnts : Integer;
  gNeedAnts  : Integer;
  gExitIdx   : Integer;
  gState     : Integer;
  gFrame     : Integer;
  gSweep     : Integer;
  gScanIdx   : Integer;
  gBudget    : Integer;
  gAct       : Integer;
  gW         : Integer;
  gH         : Integer;
  gRng       : Integer;

// ****************************************************************************
// Material property & reaction tables
// ****************************************************************************

procedure DefMat(Id, Flags, BaseTile, StepKind: Integer);
begin
  MatFlags[Id] := Byte(Flags);
  MatBaseTile[Id] := Byte(BaseTile);
  MatStepKind[Id] := Byte(StepKind);
  if (StepKind <> SK_NONE) and (StepKind <> SK_BLAST) then
    gReact[Id shl 4] := R_MOVE;
end;

procedure SetReact(Mover, Target, Outcome: Integer);
begin
  gReact[(Mover shl 4) or Target] := Byte(Outcome);
end;

procedure SetReact2(A, B, Outcome: Integer);
begin
  gReact[(A shl 4) or B] := Byte(Outcome);
  gReact[(B shl 4) or A] := Byte(Outcome);
end;

procedure InitMaterials;
begin
  FillChar(MatFlags, SizeOf(MatFlags), 0);
  FillChar(MatBaseTile, SizeOf(MatBaseTile), 0);
  FillChar(MatStepKind, SizeOf(MatStepKind), 0);
  FillChar(gReact, SizeOf(gReact), 0);

  DefMat(M_EMPTY,    0,                                            T_EMPTY,        SK_NONE);
  DefMat(M_LAVA,     MF_DEADLY or MF_LIQUID or MF_VISCOUS,         T_LAVA_BASE,    SK_LIQUID);
  DefMat(M_ACID,     MF_DEADLY or MF_LIQUID or MF_DIFFUSE,         T_ACID_BASE,    SK_LIQUID);
  DefMat(M_DIRT,     MF_VARIANTS,                                  T_DIRT_VAR,     SK_NONE);
  DefMat(M_WATER,    MF_LIQUID or MF_DIFFUSE,                      T_WATER_BASE,   SK_LIQUID);
  DefMat(M_GAS,      MF_DEADLY or MF_VARIANTS,                     T_GAS_VAR,      SK_GAS);
  DefMat(M_BOULDER,  0,                                            T_BOULDER,      SK_FALL);
  DefMat(M_ROCK,     MF_SOLID or MF_VARIANTS,                      T_ROCK_VAR,     SK_NONE);
  DefMat(M_OBSIDIAN, MF_SOLID or MF_VARIANTS or MF_BLASTPROOF,     T_OBSIDIAN_VAR, SK_NONE);
  DefMat(M_BLAST,    MF_DEADLY,                                    T_BLAST,        SK_BLAST);
  DefMat(M_EXIT,     MF_SOLID,                                     T_EXIT_CLOSED,  SK_NONE);
  DefMat(M_ANT,      MF_SOLID,                                     T_ANT_IDLE_BASE, SK_NONE);
  DefMat(M_SUGAR,    0,                                            T_SUGAR,        SK_FALL);

  // Symmetric contact reactions
  SetReact2(M_WATER,   M_LAVA,  R_MAT or M_ROCK);
  SetReact2(M_WATER,   M_ACID,  R_MAT or M_GAS);
  SetReact2(M_LAVA,    M_ACID,  R_MAT or M_BLAST3);
  SetReact2(M_GAS,     M_LAVA,  R_MAT or M_SUGAR);
  SetReact2(M_SUGAR,   M_WATER, R_MAT or M_EMPTY);
  SetReact2(M_BOULDER, M_ACID,  R_CORRODE);

  // Directed swaps, etching & hazards hitting inactive ants (water stays blocked)
  SetReact(M_GAS,     M_WATER, R_SWAP);
  SetReact(M_BOULDER, M_GAS,   R_SWAP);
  SetReact(M_BOULDER, M_WATER, R_SWAP);
  SetReact(M_BOULDER, M_LAVA,  R_SWAP);
  SetReact(M_SUGAR,   M_GAS,   R_SWAP);
  SetReact(M_SUGAR,   M_ACID,  R_SWAP);
  SetReact(M_ACID,    M_ROCK,  R_ETCH);
  SetReact(M_BOULDER, M_ANT,   R_MOVE);
  SetReact(M_SUGAR,   M_ANT,   R_MOVE);
  SetReact(M_LAVA,    M_ANT,   R_MOVE);
  SetReact(M_ACID,    M_ANT,   R_MOVE);
  SetReact(M_GAS,     M_ANT,   R_MOVE);
end;

// ****************************************************************************
// Asset loading (4-bpp RLE packs + Pix8Remap)
// ****************************************************************************

{$hot}
procedure Unpack4(Src: PByteArr; var Off: Integer; Count: Integer);
var
  OutI, H, N: Integer;
  V: Byte;
begin
  OutI := 0;
  while OutI < Count do
  begin
    H := Src^[Off];
    Off := Off + 1;
    if (H and $80) <> 0 then
    begin
      N := (H and $7F) + 1;
      V := Src^[Off];
      Off := Off + 1;
      FillChar(gMap[OutI], N, V);
      OutI := OutI + N;
    end
    else
    begin
      N := H + 1;
      while N > 0 do
      begin
        V := Src^[Off];
        Off := Off + 1;
        gMap[OutI] := V shr 4;
        gMap[OutI + 1] := V and 15;
        OutI := OutI + 2;
        N := N - 1;
      end;
    end;
  end;
end;

procedure ReadLevelMap(Lv: Integer);
var
  Off, I, Y: Integer;
begin
  Off := 1;
  for I := 0 to Lv do
    Unpack4(LevelsBin, Off, VIS_W * VIS_H);
  for Y := VIS_H - 1 downto 0 do
    Move(gMap[Y * VIS_W], gMap[((Y + 1) shl 5) + 1], VIS_W);
end;

procedure DefRemap(Slot: Integer; const Src: TTileBuf; const Lut: TLut16);
var
  Tmp: TTileBuf;
begin
  Move(Src, Tmp, 64);
  Pix8Remap(Tmp, 64, Lut);
  DefineTile(Slot, Tmp, 0);
end;

procedure DefLiqFrame(Base, I: Integer; const Buf: TTileBuf);
begin
  if I <= 2 then
    DefineTile(Base + I, Buf, 0)
  else if I = 3 then
  begin
    DefineTile(Base + 4, Buf, 0);
    DefineTile(Base + 5, Buf, 0);
  end
  else if I = 4 then
  begin
    DefineTile(Base + 6, Buf, 0);
    DefineTile(Base + 7, Buf, 0);
  end
  else
    DefineTile(Base + 8 + (I - 5), Buf, 0);
end;

procedure DefLiqGlyphs(Base: Integer; FullCh: Char; Fg, Bg: Integer);
const
  LiqSCh: String[3] = '_-=';
var
  I: Integer;
  SC: Char;
begin
  for I := 0 to 2 do
  begin
    SC := LiqSCh[I + 1];
    DefineTileGlyph(Base + I, SC, SC, Fg, 0);
  end;
  DefineTileGlyph(Base + 4, 'o', ' ', Fg, 0);
  DefineTileGlyph(Base + 5, 'o', ' ', Fg, 0);
  DefineTileGlyph(Base + 6, '|', '|', Fg, 0);
  DefineTileGlyph(Base + 7, '|', '|', Fg, 0);
  for I := 0 to 3 do
    DefineTileGlyph(Base + 8 + I, FullCh, FullCh, Fg, Bg);
end;

procedure LoadTiles;
const
  DirCh: String[4] = '^>v<';
var
  Buf, Tmp: TTileBuf;
  Off, I, D, S: Integer;
  DC: Char;
begin
  SetTilePalette(TilesBin^, 16);
  Off := 48;

  // Block 1 (0..19): 20 hires ant frames -> slots 1..20
  for I := T_HIRES_START to T_HIRES_END do
  begin
    Unpack4(TilesBin, Off, 64);
    DefineTile(I, gMap, TileFlagHiRes);
  end;

  // Block 2 (20..34): 15 lores map frames -> slots 96..110
  for I := T_LORES_START to T_LORES_END do
  begin
    Unpack4(TilesBin, Off, 64);
    DefineTile(I, gMap, 0);
  end;

  // Block 3 (35..43): 9 generated liquid/speckle frames -> Water, Lava, Acid + Dirt, Gas
  for I := 0 to 8 do
  begin
    Unpack4(TilesBin, Off, 64);
    Move(gMap, Buf, 64);
    DefLiqFrame(T_WATER_BASE, I, Buf);
    Move(Buf, Tmp, 64);
    Pix8Remap(Tmp, 64, LavaLut);
    DefLiqFrame(T_LAVA_BASE, I, Tmp);
    Move(Buf, Tmp, 64);
    Pix8Remap(Tmp, 64, AcidLut);
    DefLiqFrame(T_ACID_BASE, I, Tmp);
    if I >= 5 then
    begin
      S := I - 5;
      DefRemap(T_DIRT_VAR + ((S + 1) and 3), Buf, DirtLut);
      DefRemap(T_GAS_VAR + ((S + 3) and 3), Buf, GasLut);
    end;
  end;

  // Text-terminal glyph fallbacks
  for D := 0 to 3 do
  begin
    DC := DirCh[D + 1];
    DefineTileGlyph(T_ANT_ACT_BASE + (D shl 1), DC, DC, 0, 9);
    DefineTileGlyph(T_ANT_ACT_BASE + (D shl 1) + 1, DC, DC, 0, 9);
    DefineTileGlyph(T_ANT_STEP_BASE + (D shl 1), '.', '.', 9, 0);
    DefineTileGlyph(T_ANT_STEP_BASE + (D shl 1) + 1, DC, DC, 0, 9);
    DefineTileGlyph(T_ANT_IDLE_BASE + D, DC, DC, 3, 4);
  end;
  DefineTileGlyph(T_EMPTY, ' ', ' ', 0, 0);
  DefineTileGlyph(T_BOULDER, '(', ')', 3, 1);
  DefineTileGlyph(T_SUGAR, '*', '*', 3, 0);
  DefineTileGlyph(T_EXIT_CLOSED, 'X', 'X', 4, 2);
  DefineTileGlyph(T_EXIT_OPEN, 'O', 'O', 0, 9);
  for I := 0 to 2 do
    DefineTileGlyph(T_BLAST + I, '*', '*', 9, 4);
  for I := 0 to 3 do
  begin
    DefineTileGlyph(T_DIRT_VAR + I, ':', ':', 2, 0);
    DefineTileGlyph(T_ROCK_VAR + I, '#', '#', 3, 1);
    DefineTileGlyph(T_OBSIDIAN_VAR + I, '#', '#', 1, 0);
    DefineTileGlyph(T_GAS_VAR + I, '.', ',', 6, 0);
  end;
  DefLiqGlyphs(T_WATER_BASE, '~', 5, 8);
  DefLiqGlyphs(T_LAVA_BASE, '^', 9, 4);
  DefLiqGlyphs(T_ACID_BASE, '~', 3, 7);
end;

// ****************************************************************************
// Rendering & HUD
// ****************************************************************************

{$hot}
function NextRand: Integer;
begin
  gRng := gRng xor (gRng shl 7);
  gRng := gRng xor ((gRng and $FFFF) shr 9);
  gRng := gRng xor (gRng shl 8);
  gRng := gRng and $FFFF;
  NextRand := gRng;
end;

procedure PrintText(Col, Row: Integer; const S: String);
begin
  if Length(S) > 0 then
    WriteTiles(gOriginX + Col, gOriginY + Row, S[1], Length(S));
end;

procedure PrintRatio(Col, Row, A, B: Integer);
var
  S: String[3];
begin
  SetLength(S, 3);
  S[1] := Chr(48 + A);
  S[2] := '/';
  S[3] := Chr(48 + B);
  PrintText(Col, Row, S);
end;

procedure DrawAnt;
begin
  if gAntIdx >= 0 then
    DrawTile(gMapOX + (gAntIdx and 31), gMapOY + (gAntIdx shr 5),
             T_ANT_ACT_BASE + (gAntDir shl 1));
end;

{$hot}
procedure DrawCell(Idx: Integer);
var
  M, K, Sub, T: Integer;
begin
  if Idx = gAntIdx then Exit;
  gBudget := gBudget - COST_DRAW;
  M := gMap[Idx];
  K := M and $0F;
  Sub := (M shr 4) and 7;
  if ((MatFlags[K] and MF_LIQUID) <> 0) and (Sub = 3) then
    T := Integer(MatBaseTile[K]) + 8 + (Idx and 3)
  else
    T := Integer(MatBaseTile[K]) + Sub;
  DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5), T);
end;

procedure FinishStep;
begin
  if gStepTimer <= 0 then Exit;
  gStepTimer := 0;
  DrawCell(gStepFrom);
  DrawAnt;
end;

procedure DrawHud;
var
  Ch: String[1];
  SX: Integer;
begin
  SetLength(Ch, 1);
  if gSideHud then
  begin
    SX := VIS_W + 1;
    DrawTile(gOriginX + SX, gOriginY, T_ANT_ACT_BASE);
    PrintText(SX + 2, 0, 'ANTS');

    Ch[1] := Chr(49 + gCurLevel);
    PrintText(SX, 2, 'CAVE ');
    PrintText(SX + 5, 2, Ch);

    DrawTile(gOriginX + SX, gOriginY + 4, T_SUGAR);
    PrintRatio(SX + 2, 4, gSugar, gNeedSugar);

    DrawTile(gOriginX + SX, gOriginY + 6, T_EXIT_OPEN);
    PrintRatio(SX + 2, 6, gSavedAnts, gNeedAnts);

    Ch[1] := Chr(48 + gAliveAnts);
    PrintText(SX, 8, 'LEFT ');
    PrintText(SX + 5, 8, Ch);

    if gState = ST_WON then
      PrintText(SX, 10, 'WIN! SPC')
    else if gState = ST_LOST then
      PrintText(SX, 10, 'FAIL! R ')
    else
      PrintText(SX, 10, '        ');

    PrintText(SX, 14, 'TAB:ANT ');
    PrintText(SX, 15, 'R:RETRY ');
    PrintText(SX, 16, 'N/B:CAVE');
    PrintText(SX, 17, 'Q:QUIT  ');
  end
  else
  begin
    Ch[1] := Chr(49 + gCurLevel);
    PrintText(0, 0, 'CAVE ');
    PrintText(5, 0, Ch);
    PrintText(8, 0, 'S:');
    PrintRatio(10, 0, gSugar, gNeedSugar);
    PrintText(15, 0, 'A:');
    PrintRatio(17, 0, gSavedAnts, gNeedAnts);
    Ch[1] := Chr(48 + gAliveAnts);
    PrintText(22, 0, 'ANT:');
    PrintText(26, 0, Ch);

    if gState = ST_WON then
      PrintText(0, VIS_H + 1, 'WIN! SPACE:NEXT  R:RETRY     ')
    else if gState = ST_LOST then
      PrintText(0, VIS_H + 1, 'FAILED! R:RETRY  N:NEXT      ')
    else
      PrintText(0, VIS_H + 1, 'TAB:ANT R:RETRY N:NEXT Q:QUIT');
  end;
end;

// ****************************************************************************
// Level state & ant helpers
// ****************************************************************************

procedure SelectNextAnt;
var
  Start, I: Integer;
begin
  FinishStep;
  Start := gAntIdx;
  if gAntIdx >= 0 then
  begin
    gMap[gAntIdx] := Byte(M_ANT or (gAntDir shl 4));
    gAntIdx := -1;
    DrawCell(Start);
  end;
  if Start < 33 then Start := SCAN_LAST;
  I := Start;
  while True do
  begin
    I := I + 1;
    if I > SCAN_LAST then I := 33;
    if (gMap[I] and $0F) = M_ANT then
    begin
      gAntDir := (gMap[I] shr 4) and 3;
      gMap[I] := M_EMPTY;
      gAntIdx := I;
      DrawAnt;
      Exit;
    end;
    if I = Start then Exit;
  end;
end;

procedure KillAnt(DeathIdx: Integer; IsActive: Boolean; AntTile: Integer);
var
  OldIdx: Integer;
begin
  if gDeathTimer > 0 then DrawCell(gDeathIdx);
  gDeathIdx := DeathIdx;
  gDeathAntTile := AntTile;
  gDeathTimer := DEATH_FRAMES;

  if IsActive then
  begin
    if gStepTimer > 0 then FinishStep;
    OldIdx := gAntIdx;
    gAntIdx := -1;
    DrawCell(OldIdx);
  end
  else
    DrawCell(DeathIdx);

  gAliveAnts := gAliveAnts - 1;
  if (gState = ST_PLAYING) and (gSavedAnts + gAliveAnts < gNeedAnts) then
    gState := ST_LOST
  else if IsActive and (gAliveAnts > 0) then
    SelectNextAnt;
  DrawHud;
end;

procedure SaveAnt;
var
  OldIdx: Integer;
begin
  if gAntIdx < 0 then Exit;
  if gStepTimer > 0 then FinishStep;
  OldIdx := gAntIdx;
  gAntIdx := -1;
  DrawCell(OldIdx);
  gAliveAnts := gAliveAnts - 1;
  gSavedAnts := gSavedAnts + 1;
  if gSavedAnts >= gNeedAnts then
    gState := ST_WON
  else if gAliveAnts > 0 then
    SelectNextAnt;
  DrawHud;
end;

procedure LoadLevel(Lv: Integer);
var
  Idx, X, Y, M: Integer;
begin
  gCurLevel := Lv;
  if Lv <= MAX_LEVEL then
  begin
    gNeedSugar := LevelNeedSugar[Lv];
    gNeedAnts := LevelNeedAnts[Lv];
  end
  else
  begin
    gNeedSugar := 4;
    gNeedAnts := 1;
  end;
  gSugar := 0;
  gSavedAnts := 0;
  gExitIdx := -1;
  gState := ST_PLAYING;
  gFrame := 0;
  gSweep := 0;
  gRng := $5A3C;
  gScanIdx := 33;
  gAliveAnts := 0;
  gAntIdx := -1;
  gAntDir := DIR_RIGHT;
  gStepTimer := 0;
  gDeathTimer := 0;

  ReadLevelMap(Lv);
  for X := 0 to 31 do
  begin
    gMap[X] := M_OBSIDIAN;
    gMap[BOT_ROW_OFF + X] := M_OBSIDIAN;
  end;
  for Y := 1 to VIS_H do
  begin
    gMap[Y shl 5] := M_OBSIDIAN;
    gMap[(Y shl 5) + 31] := M_OBSIDIAN;
  end;
  for Idx := 33 to SCAN_LAST do
  begin
    M := gMap[Idx];
    if M = M_EXIT then
    begin
      gExitIdx := Idx;
      if gNeedSugar = 0 then gMap[Idx] := M_EXIT_OPEN;
    end
    else if M = M_ANT then
    begin
      gAliveAnts := gAliveAnts + 1;
      if gAntIdx < 0 then
      begin
        gAntIdx := Idx;
        gMap[Idx] := M_EMPTY;
      end
      else
        gMap[Idx] := Byte(M_ANT or (DIR_RIGHT shl 4));
    end
    else if (MatFlags[M] and MF_VARIANTS) <> 0 then
      gMap[Idx] := Byte(M or ((NextRand and 3) shl 4))
    else if (MatFlags[M] and MF_LIQUID) <> 0 then
      gMap[Idx] := Byte(M or LIQ_FULL);
  end;

  ClearTiles(T_EMPTY);
  for Y := 1 to VIS_H do
  begin
    Idx := (Y shl 5) + 1;
    for X := 1 to VIS_W do
    begin
      DrawCell(Idx);
      Idx := Idx + 1;
    end;
  end;
  DrawAnt;
  DrawHud;
  gBudget := 0;
end;

// ****************************************************************************
// Cellular-automata physics (budgeted linear cursor + touched bitmask)
// ****************************************************************************

{$hot}
function LiquidAmount(M: Integer): Integer;
begin
  LiquidAmount := ((M shr 4) and 3) + 1;
end;

{$hot}
function MakeLiquid(Kind, Amt: Integer; Falling: Boolean): Integer;
begin
  if Amt <= 0 then
    MakeLiquid := M_EMPTY
  else
  begin
    if Amt > 4 then Amt := 4;
    if Falling then
      MakeLiquid := Kind or ((Amt - 1) shl 4) or LIQ_FALL
    else
      MakeLiquid := Kind or ((Amt - 1) shl 4);
  end;
end;

{$hot}
procedure SetCell(Idx, Mat: Integer);
var
  OldM, AntTile: Integer;
  IsActive: Boolean;
  Stored: Byte;
begin
  OldM := gMap[Idx];
  if (Idx > gScanIdx) and (MatStepKind[Mat and $0F] <> SK_NONE) then
    Stored := Byte(Mat or F_MOVED)
  else
    Stored := Byte(Mat);

  IsActive := Idx = gAntIdx;
  if IsActive or ((OldM and $0F) = M_ANT) then
  begin
    if Mat = M_SUGAR then
    begin
      if IsActive then gMap[Idx] := M_EMPTY;
      gSugar := gSugar + 1;
      if (gSugar = gNeedSugar) and (gExitIdx >= 0) then
      begin
        gMap[gExitIdx] := M_EXIT_OPEN;
        DrawCell(gExitIdx);
      end;
      DrawHud;
      DrawCell(Idx);
      Exit;
    end;
    gMap[Idx] := Stored;
    if (Mat = M_BOULDER) or ((MatFlags[Mat and $0F] and (MF_DEADLY or MF_SOLID)) <> 0) then
    begin
      if IsActive then
        AntTile := T_ANT_ACT_BASE + (gAntDir shl 1)
      else
        AntTile := T_ANT_IDLE_BASE + ((OldM shr 4) and 3);
      KillAnt(Idx, IsActive, AntTile);
    end
    else
      DrawCell(Idx);
    Exit;
  end;

  if (OldM and $0F) = M_EXIT then
  begin
    gExitIdx := -1;
    if gState = ST_PLAYING then gState := ST_LOST;
    DrawHud;
  end;

  gMap[Idx] := Stored;
  DrawCell(Idx);
end;

{$hot}
procedure MoveTo(I1, I2, Mat: Integer);
begin
  gMap[I1] := M_EMPTY;
  DrawCell(I1);
  SetCell(I2, Mat);
end;

// Apply table-driven contact outcome for Mover (at Idx) entering NIdx.
{$hot}
function TryReact(Idx, NIdx, Mover: Integer; AllowSwap: Boolean): Boolean;
var
  NM, MK, NK, R, Amt: Integer;
begin
  NM := gMap[NIdx];
  MK := Mover and $0F;
  NK := NM and $0F;
  R := gReact[(MK shl 4) or NK];
  if R = R_BLOCK then
  begin
    TryReact := False;
    Exit;
  end;
  if R = R_MOVE then
  begin
    MoveTo(Idx, NIdx, Mover);
    TryReact := True;
    Exit;
  end;
  if R = R_SWAP then
  begin
    if not AllowSwap then
    begin
      TryReact := False;
      Exit;
    end;
    if (MatFlags[NK] and MF_LIQUID) <> 0 then NM := NM and (not LIQ_FALL);
    SetCell(Idx, NM and $7F);
    SetCell(NIdx, Mover);
    TryReact := True;
    Exit;
  end;
  if R = R_CORRODE then
  begin
    if MK = M_ACID then
    begin
      Amt := LiquidAmount(Mover);
      if (Amt < 2) or ((NextRand and 3) <> 0) then
      begin
        TryReact := False;
        Exit;
      end;
      gMap[Idx] := M_EMPTY;
      DrawCell(Idx);
      SetCell(NIdx, MakeLiquid(M_ACID, Amt - 2, (Mover and LIQ_FALL) <> 0));
    end
    else
    begin
      Amt := LiquidAmount(NM);
      if Amt >= 2 then
      begin
        if (NextRand and 3) <> 0 then
        begin
          TryReact := False;
          Exit;
        end;
        gMap[Idx] := M_EMPTY;
        DrawCell(Idx);
        SetCell(NIdx, MakeLiquid(M_ACID, Amt - 2, False));
      end
      else
      begin
        SetCell(Idx, MakeLiquid(M_ACID, Amt, False));
        SetCell(NIdx, Mover);
      end;
    end;
    TryReact := True;
    Exit;
  end;
  if R = R_ETCH then
  begin
    Amt := LiquidAmount(Mover);
    if (Amt < 2) or ((NextRand and 3) <> 0) then
    begin
      TryReact := False;
      Exit;
    end;
    SetCell(Idx, MakeLiquid(M_ACID, Amt - 2, False));
    SetCell(NIdx, M_BOULDER);
    TryReact := True;
    Exit;
  end;
  // Direct material transformation (R_MAT or Mat)
  gMap[Idx] := M_EMPTY;
  DrawCell(Idx);
  SetCell(NIdx, R and $7F);
  TryReact := True;
end;

procedure BlastCross(Idx, ChildMat: Integer);
var
  K, NIdx, M, MK: Integer;
begin
  for K := 0 to 3 do
  begin
    if K = 0 then NIdx := Idx - 32
    else if K = 1 then NIdx := Idx + 32
    else if K = 2 then NIdx := Idx - 1
    else NIdx := Idx + 1;
    M := gMap[NIdx] and $7F;
    MK := M and $0F;
    if ((MatFlags[MK] and MF_BLASTPROOF) = 0) and ((MK <> M_BLAST) or (M < ChildMat)) then
      SetCell(NIdx, ChildMat);
  end;
end;

procedure StepBlast(Idx, M: Integer);
begin
  if M = M_BLAST1 then
  begin
    gMap[Idx] := M_EMPTY;
    DrawCell(Idx);
  end
  else if M = M_BLAST2 then
  begin
    BlastCross(Idx, M_BLAST1);
    gMap[Idx] := M_EMPTY;
    DrawCell(Idx);
  end
  else
  begin
    BlastCross(Idx, M_BLAST2);
    gMap[Idx] := M_BLAST1;
  end;
end;

{$hot}
procedure StepBoulderOrSugar(Idx, M, DirPref: Integer);
var
  Below, DownI, SideI, D, K: Integer;
begin
  DownI := Idx + 32;
  if TryReact(Idx, DownI, M, True) then Exit;

  Below := gMap[DownI] and $0F;
  if (Below = M_BOULDER) or (Below = M_SUGAR) then
  begin
    D := DirPref;
    for K := 0 to 1 do
    begin
      SideI := Idx + D;
      if (gMap[SideI] = M_EMPTY) and
         ((gMap[SideI + 32] = M_EMPTY) or ((gMap[SideI + 32] and $0F) = M_GAS)) then
      begin
        MoveTo(Idx, SideI, M);
        Exit;
      end;
      D := -D;
    end;
  end;
end;

// Try moving liquid at Idx vertically/diagonally into NIdx (falling).
{$hot}
function FallLiquidInto(Idx, NIdx, Kind, Amt: Integer): Boolean;
var
  NM, NAmt, Room: Integer;
begin
  if (gStepTimer > 0) and (NIdx = gStepTo) and ((MatFlags[Kind] and MF_DEADLY) <> 0) then
  begin
    FallLiquidInto := False;
    Exit;
  end;
  NM := gMap[NIdx];
  if (NM and $0F) = Kind then
  begin
    NAmt := LiquidAmount(NM);
    if NAmt < 4 then
    begin
      Room := 4 - NAmt;
      if Amt <= Room then
      begin
        gMap[Idx] := M_EMPTY;
        DrawCell(Idx);
        SetCell(NIdx, MakeLiquid(Kind, NAmt + Amt, (NM and LIQ_FALL) <> 0));
      end
      else
      begin
        SetCell(Idx, MakeLiquid(Kind, Amt - Room, False));
        SetCell(NIdx, MakeLiquid(Kind, 4, (NM and LIQ_FALL) <> 0));
      end;
      FallLiquidInto := True;
      Exit;
    end;
    FallLiquidInto := False;
    Exit;
  end;
  FallLiquidInto := TryReact(Idx, NIdx, MakeLiquid(Kind, Amt, True), False);
end;

{$hot}
procedure StepGas(Idx, DirPref: Integer);
var
  K, D, NIdx, NM, R: Integer;
begin
  if (gSweep and 1) <> 0 then Exit;
  NIdx := Idx - 32;
  if (gStepTimer > 0) and (NIdx = gStepTo) then Exit;
  if TryReact(Idx, NIdx, M_GAS, True) then Exit;
  NM := gMap[NIdx];
  if ((NM and $0F) = M_GAS) and (gMap[NIdx - 32] = M_EMPTY) then Exit;

  D := DirPref;
  for K := 0 to 1 do
  begin
    if ((gStepTimer = 0) or ((Idx + D) <> gStepTo)) and
       TryReact(Idx, Idx + D, M_GAS, False) then
      Exit;
    D := -D;
  end;

  // Low-frequency shimmer on settled gas
  R := NextRand;
  if (R and 15) = 0 then
    DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5),
             T_GAS_VAR + ((R shr 4) and 3));
end;

{$hot}
procedure StepLiquid(Idx, M, DirPref: Integer);
var
  Kind, Flags, Amt, K, D, NIdx, NM, NAmt, Give, R: Integer;
  WasFall, OnBoulder: Boolean;
begin
  Kind := M and $0F;
  Flags := MatFlags[Kind];
  if ((Flags and MF_VISCOUS) <> 0) and ((gSweep and 1) <> 0) then Exit;

  Amt := LiquidAmount(M);
  WasFall := (M and LIQ_FALL) <> 0;

  // 1. Vertical fall / merge / contact reaction (defer boulder contact until flow-around fails)
  NIdx := Idx + 32;
  OnBoulder := (gMap[NIdx] and $0F) = M_BOULDER;
  if (not OnBoulder) and FallLiquidInto(Idx, NIdx, Kind, Amt) then Exit;

  // 1b. Spill diagonally off a boulder's shoulder into open/same-liquid space
  if OnBoulder then
  begin
    D := DirPref;
    for K := 0 to 1 do
    begin
      NIdx := Idx + 32 + D;
      NM := gMap[NIdx];
      if ((NM = M_EMPTY) or ((NM and $0F) = Kind)) and
         FallLiquidInto(Idx, NIdx, Kind, Amt) then
        Exit;
      D := -D;
    end;
    NIdx := Idx + 32;
  end;

  // Stay in waterfall stream while cell directly below is still falling
  NM := gMap[NIdx];
  if ((NM and $0F) = Kind) and ((NM and LIQ_FALL) <> 0) then
  begin
    if not WasFall then
    begin
      gMap[Idx] := Byte(MakeLiquid(Kind, Amt, True));
      DrawCell(Idx);
    end;
    Exit;
  end;

  // Just landed: flatten from falling blob to settled pool tile
  if WasFall then
  begin
    gMap[Idx] := Byte(MakeLiquid(Kind, Amt, False));
    DrawCell(Idx);
  end;

  // 2. Sideways equalization (empty = 0) and contact reactions
  D := DirPref;
  for K := 0 to 1 do
  begin
    NIdx := Idx + D;
    NM := gMap[NIdx];
    if (NM = M_EMPTY) and (gStepTimer > 0) and (NIdx = gStepTo) and ((Flags and MF_DEADLY) <> 0) then
    begin
      D := -D;
      Continue;
    end;
    if (NM = M_EMPTY) or ((NM and $0F) = Kind) then
    begin
      if NM = M_EMPTY then NAmt := 0 else NAmt := LiquidAmount(NM);
      if Amt >= NAmt + 2 then
      begin
        Give := (Amt - NAmt) shr 1;
        SetCell(Idx, MakeLiquid(Kind, Amt - Give, False));
        SetCell(NIdx, MakeLiquid(Kind, NAmt + Give, False));
        Exit;
      end;
      // 1-unit puddle steps orthogonally off a ledge (falls straight down next sweep)
      if (Amt = 1) and (NM = M_EMPTY) and (gMap[NIdx + 32] = M_EMPTY) then
      begin
        MoveTo(Idx, NIdx, MakeLiquid(Kind, 1, False));
        Exit;
      end;
    end
    else if TryReact(Idx, NIdx, MakeLiquid(Kind, Amt, False), False) then
      Exit;
    D := -D;
  end;

  // 2b. Trapped on top of a boulder (couldn't flow around): lava welds -> rock, acid corrodes
  if OnBoulder then
  begin
    if Kind = M_LAVA then
    begin
      if (Amt >= 2) and ((NextRand and 1) = 0) then
      begin
        SetCell(Idx, MakeLiquid(M_LAVA, Amt - 2, False));
        SetCell(Idx + 32, M_ROCK);
        Exit;
      end;
    end
    else if Kind = M_ACID then
    begin
      if TryReact(Idx, Idx + 32, MakeLiquid(Kind, Amt, False), False) then Exit;
    end;
  end;

  // 3. Random 1-step swap for non-viscous liquids so shallow pools diffuse flat
  if ((Flags and MF_DIFFUSE) <> 0) and (Amt >= 2) then
  begin
    R := NextRand;
    if (R and 1) = 0 then
    begin
      if (R and 2) <> 0 then D := 1 else D := -1;
      NIdx := Idx + D;
      NM := gMap[NIdx];
      if ((NM and $0F) = Kind) and (LiquidAmount(NM) = Amt - 1) then
      begin
        SetCell(Idx, MakeLiquid(Kind, Amt - 1, False));
        SetCell(NIdx, MakeLiquid(Kind, Amt, False));
        Exit;
      end;
    end;
  end;

  // 4. Shimmer on settled 100% liquids; slow evaporation on thin 1-unit puddles
  if (Amt = 4) and (Idx <> gAntIdx) then
  begin
    R := NextRand;
    if (R and 15) = 0 then
      DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5),
               Integer(MatBaseTile[Kind]) + 8 + ((R shr 4) and 3));
  end
  else if Amt = 1 then
  begin
    if (NextRand and 31) = 0 then
      SetCell(Idx, M_EMPTY);
  end;
end;

{$hot}
procedure SimBudget;
var
  Idx, DirPref, M, SK: Integer;
begin
  gBudget := gBudget + SIM_BUDGET;
  Idx := gScanIdx;
  if (gSweep and 1) = 0 then DirPref := 1 else DirPref := -1;

  while gBudget > 0 do
  begin
    M := gMap[Idx];
    if (M and F_MOVED) <> 0 then
    begin
      gMap[Idx] := Byte(M and $7F);
      gBudget := gBudget - COST_STATIC;
    end
    else
    begin
      SK := MatStepKind[M and $0F];
      if SK = SK_NONE then
        gBudget := gBudget - COST_STATIC
      else
      begin
        gScanIdx := Idx;
        gBudget := gBudget - COST_CHECK;
        case SK of
          SK_LIQUID: StepLiquid(Idx, M, DirPref);
          SK_GAS:    StepGas(Idx, DirPref);
          SK_FALL:   StepBoulderOrSugar(Idx, M, DirPref);
          SK_BLAST:  StepBlast(Idx, M);
        end;
      end;
    end;

    Idx := Idx + 1;
    if (Idx and 31) = 31 then
    begin
      Idx := Idx + 2;
      if Idx > SCAN_LAST then
      begin
        Idx := 33;
        gSweep := gSweep + 1;
        if (gSweep and 1) = 0 then DirPref := 1 else DirPref := -1;
      end;
    end;
  end;

  gScanIdx := Idx;
end;

// ****************************************************************************
// Player input & 4-way movement
// ****************************************************************************

procedure TryMoveAnt(Delta: Integer);
var
  OldIdx, NIdx, PushI, Target, TK, Dir: Integer;
begin
  if (gState <> ST_PLAYING) or (gAntIdx < 0) then Exit;
  FinishStep;

  if Delta = -32 then Dir := DIR_UP
  else if Delta = 1 then Dir := DIR_RIGHT
  else if Delta = 32 then Dir := DIR_DOWN
  else Dir := DIR_LEFT;

  OldIdx := gAntIdx;
  if gAntDir <> Dir then
  begin
    gAntDir := Dir;
    DrawAnt;
  end;
  NIdx := OldIdx + Delta;
  Target := gMap[NIdx];
  TK := Target and $0F;

  if Target = M_EXIT_OPEN then
  begin
    SaveAnt;
    Exit;
  end;
  if (MatFlags[TK] and MF_SOLID) <> 0 then Exit;

  if TK = M_BOULDER then
  begin
    if (Delta <> -1) and (Delta <> 1) then Exit;
    PushI := NIdx + Delta;
    if gMap[PushI] <> M_EMPTY then Exit;
    gMap[PushI] := M_BOULDER;
    gMap[NIdx] := M_EMPTY;
    DrawCell(PushI);
    TK := M_EMPTY;
  end;

  if (MatFlags[TK] and MF_DEADLY) <> 0 then
  begin
    KillAnt(NIdx, True, T_ANT_ACT_BASE + (gAntDir shl 1));
    Exit;
  end;

  if (TK = M_DIRT) or (TK = M_SUGAR) then
    gMap[NIdx] := M_EMPTY;

  gAntIdx := NIdx;
  gStepTimer := STEP_FRAMES;
  gStepFrom := OldIdx;
  gStepTo := NIdx;
  DrawTile(gMapOX + (OldIdx and 31), gMapOY + (OldIdx shr 5),
           T_ANT_STEP_BASE + (Dir shl 1));
  DrawTile(gMapOX + (NIdx and 31), gMapOY + (NIdx shr 5),
           T_ANT_STEP_BASE + (Dir shl 1) + 1);

  if TK = M_SUGAR then
  begin
    gSugar := gSugar + 1;
    if (gSugar = gNeedSugar) and (gExitIdx >= 0) then
    begin
      gMap[gExitIdx] := M_EXIT_OPEN;
      DrawCell(gExitIdx);
    end;
    DrawHud;
  end;
end;

{$hot}
function ReadAction: Integer;
var
  Ch: Char;
  Ext: Byte;
  Joy, Trg: Integer;
begin
  ReadAction := ACT_NONE;

  if gHasJoy then
  begin
    Joy := JoyState(0);
    Trg := Joy and not gPrevJoy;
    gPrevJoy := Joy;
    if (Trg and JoyFire) <> 0 then begin ReadAction := ACT_SWITCH; Exit; end;
    if (Trg and JoyStart) <> 0 then begin ReadAction := ACT_RETRY; Exit; end;
    if (Trg <> 0) or ((gFrame and 3) = 0) then
    begin
      if (Joy and JoyLeft) <> 0 then begin ReadAction := ACT_LEFT; Exit; end;
      if (Joy and JoyRight) <> 0 then begin ReadAction := ACT_RIGHT; Exit; end;
      if (Joy and JoyUp) <> 0 then begin ReadAction := ACT_UP; Exit; end;
      if (Joy and JoyDown) <> 0 then begin ReadAction := ACT_DOWN; Exit; end;
    end;
  end;

  if KeyPressed then
  begin
    Ch := ReadKey;
    if Ch = #0 then
    begin
      if KeyPressed then Ext := Ord(ReadKey) else Ext := 0;
      case Ext of
        $4B: ReadAction := ACT_LEFT;
        $4D: ReadAction := ACT_RIGHT;
        $48: ReadAction := ACT_UP;
        $50: ReadAction := ACT_DOWN;
      end;
    end
    else
    begin
      Ch := UpCase(Ch);
      case Ch of
        'A': ReadAction := ACT_LEFT;
        'D': ReadAction := ACT_RIGHT;
        'W': ReadAction := ACT_UP;
        'S': ReadAction := ACT_DOWN;
        #9, ' ', #13: ReadAction := ACT_SWITCH;
        'R': ReadAction := ACT_RETRY;
        'N': ReadAction := ACT_NEXT;
        'B': ReadAction := ACT_PREV;
        #27, 'Q': ReadAction := ACT_QUIT;
      end;
    end;
  end;
end;

// ****************************************************************************
// Main
// ****************************************************************************

begin
  InitMaterials;
  InitTiles;
  gHasVSync := GetRefreshRate > 0;
  gHasJoy := JoyCount > 0;
  gPrevJoy := 0;
  LoadTiles;
  LoadTileFont(32, 32, 59, COL_WHITE);
  SetTileBorder(COL_BG);

  gSideHud := TileCols >= 40;
  if gSideHud then begin gW := VIS_W + 10; gH := VIS_H; end
  else begin gW := VIS_W; gH := VIS_H + 2; end;
  gOriginX := (TileCols - gW) div 2;
  gOriginY := (TileRows - gH) div 2;
  if gOriginX < 0 then gOriginX := 0;
  if gOriginY < 0 then gOriginY := 0;
  gMapOX := gOriginX - 1;
  if gSideHud then gMapOY := gOriginY - 1 else gMapOY := gOriginY;

  gLvPtr := LevelsBin;
  gNumLevels := gLvPtr^[0];
  if gNumLevels < 1 then gNumLevels := 1;

  LoadLevel(0);

  while True do
  begin
    if gHasVSync then WaitVSync else Delay(20);
    gFrame := gFrame + 1;

    if gStepTimer > 0 then
    begin
      gStepTimer := gStepTimer - 1;
      if gStepTimer = 0 then
      begin
        DrawCell(gStepFrom);
        DrawAnt;
      end;
    end;

    if gDeathTimer > 0 then
    begin
      gDeathTimer := gDeathTimer - 1;
      if (gDeathTimer and 3) = 0 then
      begin
        if (gDeathTimer = 0) or ((gDeathTimer and 4) = 0) then
          DrawCell(gDeathIdx)
        else
          DrawTile(gMapOX + (gDeathIdx and 31), gMapOY + (gDeathIdx shr 5), gDeathAntTile);
      end;
    end;

    gAct := ReadAction;
    if gAct = ACT_QUIT then Break;

    if gState = ST_WON then
    begin
      if (gAct = ACT_SWITCH) or (gAct = ACT_NEXT) then
        LoadLevel((gCurLevel + 1) mod gNumLevels)
      else if gAct = ACT_RETRY then
        LoadLevel(gCurLevel)
      else if gAct = ACT_PREV then
        LoadLevel((gCurLevel + gNumLevels - 1) mod gNumLevels);
    end
    else if gState = ST_LOST then
    begin
      if (gAct = ACT_RETRY) or (gAct = ACT_SWITCH) then
        LoadLevel(gCurLevel)
      else if gAct = ACT_NEXT then
        LoadLevel((gCurLevel + 1) mod gNumLevels)
      else if gAct = ACT_PREV then
        LoadLevel((gCurLevel + gNumLevels - 1) mod gNumLevels);
    end
    else
      case gAct of
        ACT_LEFT:   TryMoveAnt(-1);
        ACT_RIGHT:  TryMoveAnt(1);
        ACT_UP:     TryMoveAnt(-32);
        ACT_DOWN:   TryMoveAnt(32);
        ACT_SWITCH:
          if gAliveAnts > 1 then
            SelectNextAnt;
        ACT_RETRY:  LoadLevel(gCurLevel);
        ACT_NEXT:   LoadLevel((gCurLevel + 1) mod gNumLevels);
        ACT_PREV:   LoadLevel((gCurLevel + gNumLevels - 1) mod gNumLevels);
      end;

    SimBudget;
  end;

  DoneTiles;
end.
