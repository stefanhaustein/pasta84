// ****************************************************************************
//
//  ROCK WATER LAVA - Subterranean tile puzzle for PASTA/84 (IR4th)
//
//  Boulder Dash digging + falling-sand reactions (water, lava, acid, gas,
//  boulders) + switchable ant squad on a 32x24 logical / 30x22 visible grid.
//
// ****************************************************************************
program Rwl;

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
  // Block 1: hires direct (20 ant frames from tiles.bin 0..19)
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
  // Block 3: remapped from 8 generated liquid/speckle frames (tiles.bin 35..42)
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
  M_ANT      = 11;  // inactive ant in Map (Sub = Dir 0..3); active ant is in AntIdx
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
  MF_BLASTPROOF = $10; // immune to BlastCross

  // Per-material step dispatch in MatStepKind[0..15]
  SK_NONE   = 0;
  SK_GAS    = 1;
  SK_FALL   = 2;  // boulder / sugar
  SK_LIQUID = 3;
  SK_BLAST  = 4;

  // Directed contact outcomes in React[(MoverK shl 4) or TargetK]; R_MAT or Mat = transform
  R_BLOCK   = 0;
  R_MOVE    = 1;
  R_SWAP    = 2;
  R_CORRODE = 3;  // acid dissolves boulder (cost 2, randomized)
  R_ETCH    = 4;  // acid loosens rock -> boulder (cost 2, randomized)
  R_VANISH  = 5;  // mover dissolves on contact; target stays intact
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

  SIM_BUDGET    = 48;
  COST_STATIC   = 1;
  COST_CHECK    = 3;
  COST_DRAW     = 6;
  COST_LIQ_SIDE = 9;

var
  OriginX   : Integer;
  OriginY   : Integer;
  MapOX     : Integer;
  MapOY     : Integer;
  SideHud   : Boolean;
  HasVSync  : Boolean;
  HasJoy    : Boolean;
  PrevJoy   : Integer;

  Map        : array[0..MAP_MAX_IDX] of Byte;
  MatFlags   : array[0..15] of Byte;
  MatBaseTile: array[0..15] of Byte;
  MatStepKind: array[0..15] of Byte;
  React      : array[0..255] of Byte;

  AliveAnts : Integer;
  AntIdx    : Integer;
  AntDir    : Integer;

  StepTimer : Integer;
  StepFrom  : Integer;

  DeathTimer   : Integer;
  DeathIdx     : Integer;
  DeathAntTile : Integer;

  LvPtr     : PByteArr;
  NumLevels : Integer;
  CurLevel  : Integer;
  Sugar     : Integer;
  NeedSugar : Integer;
  SavedAnts : Integer;
  NeedAnts  : Integer;
  ExitIdx   : Integer;
  State     : Integer;
  Frame     : Integer;
  Sweep     : Integer;
  ScanIdx   : Integer;
  Budget    : Integer;
  IdleSweeps: Integer;
  IsIdle    : Boolean;
  Act       : Integer;
  ViewW     : Integer;
  ViewH     : Integer;
  Rng       : Integer;

// ****************************************************************************
// Material property & reaction tables
// ****************************************************************************

procedure DefMat(Id, Flags, BaseTile, StepKind: Integer);
begin
  MatFlags[Id] := Byte(Flags);
  MatBaseTile[Id] := Byte(BaseTile);
  MatStepKind[Id] := Byte(StepKind);
  if (StepKind <> SK_NONE) and (StepKind <> SK_BLAST) then
    React[Id shl 4] := R_MOVE;
end;

procedure SetReact(Mover, Target, Outcome: Integer);
begin
  React[(Mover shl 4) or Target] := Byte(Outcome);
end;

procedure SetReact2(A, B, Outcome: Integer);
begin
  React[(A shl 4) or B] := Byte(Outcome);
  React[(B shl 4) or A] := Byte(Outcome);
end;

procedure InitMaterials;
begin
  FillChar(MatFlags, SizeOf(MatFlags), 0);
  FillChar(MatBaseTile, SizeOf(MatBaseTile), 0);
  FillChar(MatStepKind, SizeOf(MatStepKind), 0);
  FillChar(React, SizeOf(React), 0);

  DefMat(M_EMPTY,    0,                                            T_EMPTY,        SK_NONE);
  DefMat(M_LAVA,     MF_DEADLY or MF_LIQUID,                       T_LAVA_BASE,    SK_LIQUID);
  DefMat(M_ACID,     MF_DEADLY or MF_LIQUID,                       T_ACID_BASE,    SK_LIQUID);
  DefMat(M_DIRT,     MF_VARIANTS,                                  T_DIRT_VAR,     SK_NONE);
  DefMat(M_WATER,    MF_LIQUID,                                    T_WATER_BASE,   SK_LIQUID);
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
  SetReact2(M_BOULDER, M_ACID,  R_CORRODE);

  // Directed swaps, dissolving, etching & hazards hitting inactive ants (water stays blocked)
  SetReact(M_WATER,   M_SUGAR, R_MOVE);
  SetReact(M_SUGAR,   M_WATER, R_VANISH);
  SetReact(M_GAS,     M_WATER, R_SWAP);
  SetReact(M_GAS,     M_ACID,  R_SWAP);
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
      FillChar(Map[OutI], N, V);
      OutI := OutI + N;
    end
    else
    begin
      N := H + 1;
      while N > 0 do
      begin
        V := Src^[Off];
        Off := Off + 1;
        Map[OutI] := V shr 4;
        Map[OutI + 1] := V and 15;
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
    Move(Map[Y * VIS_W], Map[((Y + 1) shl 5) + 1], VIS_W);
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
var
  K: Integer;
begin
  if I <= 2 then
    DefineTile(Base + I, Buf, 0)
  else if I = 3 then
    for K := 4 to 7 do
      DefineTile(Base + K, Buf, 0)
  else
    DefineTile(Base + 8 + (I - 4), Buf, 0);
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
  for I := 4 to 7 do
    DefineTileGlyph(Base + I, 'o', ' ', Fg, 0);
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
    DefineTile(I, Map, TileFlagHiRes);
  end;

  // Block 2 (20..34): 15 lores map frames -> slots 96..110
  for I := T_LORES_START to T_LORES_END do
  begin
    Unpack4(TilesBin, Off, 64);
    DefineTile(I, Map, 0);
  end;

  // Block 3 (35..42): 8 generated liquid/speckle frames -> Water, Lava, Acid + Dirt, Gas
  for I := 0 to 7 do
  begin
    Unpack4(TilesBin, Off, 64);
    Move(Map, Buf, 64);
    DefLiqFrame(T_WATER_BASE, I, Buf);
    Move(Buf, Tmp, 64);
    Pix8Remap(Tmp, 64, LavaLut);
    DefLiqFrame(T_LAVA_BASE, I, Tmp);
    Move(Buf, Tmp, 64);
    Pix8Remap(Tmp, 64, AcidLut);
    DefLiqFrame(T_ACID_BASE, I, Tmp);
    if I >= 4 then
    begin
      S := I - 4;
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
  Rng := Rng xor (Rng shl 7);
  Rng := Rng xor ((Rng and $FFFF) shr 9);
  Rng := Rng xor (Rng shl 8);
  Rng := Rng and $FFFF;
  NextRand := Rng;
end;

procedure PrintText(Col, Row: Integer; const S: String);
begin
  if Length(S) > 0 then
    WriteTiles(OriginX + Col, OriginY + Row, S[1], Length(S));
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
  if AntIdx >= 0 then
    DrawTile(MapOX + (AntIdx and 31), MapOY + (AntIdx shr 5),
             T_ANT_ACT_BASE + (AntDir shl 1));
end;

{$hot}
procedure DrawCell(Idx: Integer);
var
  M, K, Sub, T: Integer;
begin
  if Idx = AntIdx then Exit;
  Budget := Budget - COST_DRAW;
  M := Map[Idx];
  K := M and $0F;
  Sub := (M shr 4) and 7;
  if ((MatFlags[K] and MF_LIQUID) <> 0) and (Sub = 3) then
    T := Integer(MatBaseTile[K]) + 8 + (Idx and 3)
  else
    T := Integer(MatBaseTile[K]) + Sub;
  DrawTile(MapOX + (Idx and 31), MapOY + (Idx shr 5), T);
end;

procedure FinishStep;
begin
  if StepTimer <= 0 then Exit;
  StepTimer := 0;
  DrawCell(StepFrom);
  DrawAnt;
end;

procedure DrawHud;
var
  Ch: String[1];
  SX: Integer;
begin
  SetLength(Ch, 1);
  if SideHud then
  begin
    SX := VIS_W + 1;
    DrawTile(OriginX + SX, OriginY + 0, T_ROCK_VAR);
    PrintText(SX + 2, 0, 'ROCK');
    DrawTile(OriginX + SX, OriginY + 1, T_WATER_BASE + 8);
    PrintText(SX + 2, 1, 'WATER');
    DrawTile(OriginX + SX, OriginY + 2, T_LAVA_BASE + 8);
    PrintText(SX + 2, 2, 'LAVA');

    Ch[1] := Chr(49 + CurLevel);
    PrintText(SX, 4, 'CAVE ');
    PrintText(SX + 5, 4, Ch);

    DrawTile(OriginX + SX, OriginY + 6, T_SUGAR);
    PrintRatio(SX + 2, 6, Sugar, NeedSugar);

    DrawTile(OriginX + SX, OriginY + 8, T_EXIT_OPEN);
    PrintRatio(SX + 2, 8, SavedAnts, NeedAnts);

    Ch[1] := Chr(48 + AliveAnts);
    PrintText(SX, 10, 'LEFT ');
    PrintText(SX + 5, 10, Ch);

    if State = ST_WON then
      PrintText(SX, 12, 'WIN! SPC')
    else if State = ST_LOST then
      PrintText(SX, 12, 'FAIL! R ')
    else
      PrintText(SX, 12, '        ');

    PrintText(SX, 16, 'TAB:ANT ');
    PrintText(SX, 17, 'R:RETRY ');
    PrintText(SX, 18, 'N/B:CAVE');
    PrintText(SX, 19, 'Q:QUIT  ');
  end
  else
  begin
    Ch[1] := Chr(49 + CurLevel);
    PrintText(0, 0, 'C');
    PrintText(1, 0, Ch);
    PrintText(4, 0, 'SUGAR:');
    PrintRatio(10, 0, Sugar, NeedSugar);
    PrintText(15, 0, 'ANTS:');
    PrintRatio(20, 0, SavedAnts, NeedAnts);
    Ch[1] := Chr(48 + AliveAnts);
    PrintText(24, 0, 'LEFT:');
    PrintText(29, 0, Ch);

    if State = ST_WON then
      PrintText(0, VIS_H + 1, 'WIN! SPACE:NEXT  R:RETRY     ')
    else if State = ST_LOST then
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
  Start := AntIdx;
  if AntIdx >= 0 then
  begin
    Map[AntIdx] := Byte(M_ANT or (AntDir shl 4));
    AntIdx := -1;
    DrawCell(Start);
  end;
  if Start < 33 then Start := SCAN_LAST;
  I := Start;
  while True do
  begin
    I := I + 1;
    if I > SCAN_LAST then I := 33;
    if (Map[I] and $0F) = M_ANT then
    begin
      AntDir := (Map[I] shr 4) and 3;
      Map[I] := M_EMPTY;
      AntIdx := I;
      DrawAnt;
      Exit;
    end;
    if I = Start then Exit;
  end;
end;

procedure KillAnt(Idx: Integer; IsActive: Boolean; AntTile: Integer);
var
  OldIdx: Integer;
begin
  if DeathTimer > 0 then DrawCell(DeathIdx);
  DeathIdx := Idx;
  DeathAntTile := AntTile;
  DeathTimer := DEATH_FRAMES;

  if IsActive then
  begin
    if StepTimer > 0 then FinishStep;
    OldIdx := AntIdx;
    AntIdx := -1;
    DrawCell(OldIdx);
  end
  else
    DrawCell(Idx);

  AliveAnts := AliveAnts - 1;
  if (State = ST_PLAYING) and (SavedAnts + AliveAnts < NeedAnts) then
    State := ST_LOST
  else if IsActive and (AliveAnts > 0) then
    SelectNextAnt;
  DrawHud;
end;

procedure SaveAnt;
var
  OldIdx: Integer;
begin
  if AntIdx < 0 then Exit;
  if StepTimer > 0 then FinishStep;
  OldIdx := AntIdx;
  AntIdx := -1;
  DrawCell(OldIdx);
  AliveAnts := AliveAnts - 1;
  SavedAnts := SavedAnts + 1;
  if SavedAnts >= NeedAnts then
    State := ST_WON
  else if AliveAnts > 0 then
    SelectNextAnt;
  DrawHud;
end;

procedure LoadLevel(Lv: Integer);
var
  Idx, X, Y, M: Integer;
begin
  CurLevel := Lv;
  if Lv <= MAX_LEVEL then
  begin
    NeedSugar := LevelNeedSugar[Lv];
    NeedAnts := LevelNeedAnts[Lv];
  end
  else
  begin
    NeedSugar := 4;
    NeedAnts := 1;
  end;
  Sugar := 0;
  SavedAnts := 0;
  ExitIdx := -1;
  State := ST_PLAYING;
  Frame := 0;
  Sweep := 0;
  IdleSweeps := 0;
  IsIdle := False;
  Rng := $5A3C;
  ScanIdx := 33;
  AliveAnts := 0;
  AntIdx := -1;
  AntDir := DIR_RIGHT;
  StepTimer := 0;
  DeathTimer := 0;

  ReadLevelMap(Lv);
  for X := 0 to 31 do
  begin
    Map[X] := M_OBSIDIAN;
    Map[BOT_ROW_OFF + X] := M_OBSIDIAN;
  end;
  for Y := 1 to VIS_H do
  begin
    Map[Y shl 5] := M_OBSIDIAN;
    Map[(Y shl 5) + 31] := M_OBSIDIAN;
  end;
  for Idx := 33 to SCAN_LAST do
  begin
    M := Map[Idx];
    if M = M_EXIT then
    begin
      ExitIdx := Idx;
      if NeedSugar = 0 then Map[Idx] := M_EXIT_OPEN;
    end
    else if M = M_ANT then
    begin
      AliveAnts := AliveAnts + 1;
      if AntIdx < 0 then
      begin
        AntIdx := Idx;
        Map[Idx] := M_EMPTY;
      end
      else
        Map[Idx] := Byte(M_ANT or (DIR_RIGHT shl 4));
    end
    else if (MatFlags[M] and MF_VARIANTS) <> 0 then
      Map[Idx] := Byte(M or ((NextRand and 3) shl 4))
    else if (MatFlags[M] and MF_LIQUID) <> 0 then
      Map[Idx] := Byte(M or LIQ_FULL);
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
  Budget := 0;
end;

// ****************************************************************************
// Cellular-automata physics (budgeted linear cursor + F_MOVED bit)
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
  OldM := Map[Idx];
  if (Idx > ScanIdx) and (MatStepKind[Mat and $0F] <> SK_NONE) then
    Stored := Byte(Mat or F_MOVED)
  else
    Stored := Byte(Mat);

  IsActive := Idx = AntIdx;
  if IsActive or ((OldM and $0F) = M_ANT) then
  begin
    if Mat = M_SUGAR then
    begin
      if IsActive then Map[Idx] := M_EMPTY;
      Sugar := Sugar + 1;
      if (Sugar = NeedSugar) and (ExitIdx >= 0) then
      begin
        Map[ExitIdx] := M_EXIT_OPEN;
        DrawCell(ExitIdx);
      end;
      DrawHud;
      DrawCell(Idx);
      Exit;
    end;
    Map[Idx] := Stored;
    if (Mat = M_BOULDER) or ((MatFlags[Mat and $0F] and (MF_DEADLY or MF_SOLID)) <> 0) then
    begin
      if IsActive then
        AntTile := T_ANT_ACT_BASE + (AntDir shl 1)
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
    ExitIdx := -1;
    if State = ST_PLAYING then State := ST_LOST;
    DrawHud;
  end;

  Map[Idx] := Stored;
  DrawCell(Idx);
end;

{$hot}
procedure MoveTo(I1, I2, Mat: Integer);
begin
  Map[I1] := M_EMPTY;
  DrawCell(I1);
  SetCell(I2, Mat);
end;

// Apply table-driven contact outcome for Mover (at Idx) entering NIdx.
{$hot}
function TryReact(Idx, NIdx, Mover: Integer; AllowSwap: Boolean): Boolean;
var
  NM, MK, NK, R, Amt: Integer;
begin
  NM := Map[NIdx];
  MK := Mover and $0F;
  NK := NM and $0F;
  R := React[(MK shl 4) or NK];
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
      Map[Idx] := M_EMPTY;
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
        Map[Idx] := M_EMPTY;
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
  if R = R_VANISH then
  begin
    Map[Idx] := M_EMPTY;
    DrawCell(Idx);
    TryReact := True;
    Exit;
  end;
  // Direct material transformation (R_MAT or Mat)
  Map[Idx] := M_EMPTY;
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
    M := Map[NIdx] and $7F;
    MK := M and $0F;
    if ((MatFlags[MK] and MF_BLASTPROOF) = 0) and ((MK <> M_BLAST) or (M < ChildMat)) then
      SetCell(NIdx, ChildMat);
  end;
end;

procedure StepBlast(Idx, M: Integer);
begin
  IdleSweeps := 0;
  IsIdle := False;
  if M = M_BLAST1 then
  begin
    Map[Idx] := M_EMPTY;
    DrawCell(Idx);
  end
  else if M = M_BLAST2 then
  begin
    BlastCross(Idx, M_BLAST1);
    Map[Idx] := M_EMPTY;
    DrawCell(Idx);
  end
  else
  begin
    BlastCross(Idx, M_BLAST2);
    Map[Idx] := M_BLAST1;
  end;
end;

{$hot}
procedure StepBoulderOrSugar(Idx, M, DirPref: Integer);
var
  Below, DownI, SideI, D, K: Integer;
begin
  DownI := Idx + 32;
  if TryReact(Idx, DownI, M, True) then
  begin
    IdleSweeps := 0;
    IsIdle := False;
    Exit;
  end;

  Below := Map[DownI] and $0F;
  if (Below = M_BOULDER) or (Below = M_SUGAR) then
  begin
    D := DirPref;
    for K := 0 to 1 do
    begin
      SideI := Idx + D;
      if (Map[SideI] = M_EMPTY) and
         ((Map[SideI + 32] = M_EMPTY) or ((Map[SideI + 32] and $0F) = M_GAS)) then
      begin
        MoveTo(Idx, SideI, M);
        IdleSweeps := 0;
        IsIdle := False;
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
  if (StepTimer > 0) and (NIdx = AntIdx) and ((MatFlags[Kind] and MF_DEADLY) <> 0) then
  begin
    FallLiquidInto := False;
    Exit;
  end;
  NM := Map[NIdx];
  if (NM and $0F) = Kind then
  begin
    NAmt := LiquidAmount(NM);
    if NAmt < 4 then
    begin
      Room := 4 - NAmt;
      if Amt <= Room then
      begin
        Map[Idx] := M_EMPTY;
        DrawCell(Idx);
        SetCell(NIdx, MakeLiquid(Kind, NAmt + Amt, (NM and LIQ_FALL) <> 0));
      end
      else
      begin
        SetCell(Idx, MakeLiquid(Kind, Amt - Room, False));
        SetCell(NIdx, MakeLiquid(Kind, 4, (NM and LIQ_FALL) <> 0));
      end;
      IdleSweeps := 0;
      IsIdle := False;
      FallLiquidInto := True;
      Exit;
    end;
    FallLiquidInto := False;
    Exit;
  end;
  if TryReact(Idx, NIdx, MakeLiquid(Kind, Amt, True), False) then
  begin
    IdleSweeps := 0;
    IsIdle := False;
    FallLiquidInto := True;
  end
  else
    FallLiquidInto := False;
end;

{$hot}
procedure StepGas(Idx, DirPref: Integer);
var
  K, D, NIdx, NM, R: Integer;
begin
  if (Sweep and 1) <> 0 then Exit;
  NIdx := Idx - 32;
  if (StepTimer > 0) and (NIdx = AntIdx) then Exit;
  if TryReact(Idx, NIdx, M_GAS, True) then Exit;
  NM := Map[NIdx];
  if ((NM and $0F) = M_GAS) and (Map[NIdx - 32] = M_EMPTY) then Exit;

  D := DirPref;
  for K := 0 to 1 do
  begin
    if ((StepTimer = 0) or ((Idx + D) <> AntIdx)) and
       TryReact(Idx, Idx + D, M_GAS, False) then
      Exit;
    D := -D;
  end;

  // Low-frequency shimmer on settled gas (idle cave only)
  if IsIdle then
  begin
    R := NextRand;
    if (R and 15) = 0 then
    begin
      Budget := Budget - COST_DRAW;
      DrawTile(MapOX + (Idx and 31), MapOY + (Idx shr 5),
               T_GAS_VAR + ((R shr 4) and 3));
    end;
  end;
end;

{$hot}
procedure StepLiquid(Idx, M, DirPref: Integer);
var
  Kind, Amt, K, D, NIdx, NM, NAmt, Give, R: Integer;
  WasFall, OnBoulder: Boolean;
begin
  Kind := M and $0F;

  Amt := LiquidAmount(M);
  WasFall := (M and LIQ_FALL) <> 0;

  // 1. Vertical fall / merge / contact reaction (defer boulder contact until flow-around fails)
  NIdx := Idx + 32;
  OnBoulder := (Map[NIdx] and $0F) = M_BOULDER;
  if (not OnBoulder) and FallLiquidInto(Idx, NIdx, Kind, Amt) then Exit;

  // 1b. Spill diagonally off a boulder's shoulder into open/same-liquid space
  if OnBoulder then
  begin
    D := DirPref;
    for K := 0 to 1 do
    begin
      NIdx := Idx + 32 + D;
      NM := Map[NIdx];
      if ((NM = M_EMPTY) or ((NM and $0F) = Kind)) and
         FallLiquidInto(Idx, NIdx, Kind, Amt) then
        Exit;
      D := -D;
    end;
    NIdx := Idx + 32;
  end;

  // Stay in waterfall stream while cell directly below is still falling
  NM := Map[NIdx];
  if ((NM and $0F) = Kind) and ((NM and LIQ_FALL) <> 0) then
  begin
    if not WasFall then
    begin
      Map[Idx] := Byte(MakeLiquid(Kind, Amt, True));
      DrawCell(Idx);
    end;
    Exit;
  end;

  // Just landed: flatten from falling blob to settled pool tile
  if WasFall then
  begin
    Map[Idx] := Byte(MakeLiquid(Kind, Amt, False));
    DrawCell(Idx);
  end;

  // 2. Sideways equalization (empty = 0) and contact reactions (lava steps on odd sweeps)
  if (Kind = M_LAVA) and ((Sweep and 1) = 0) then Exit;
  Budget := Budget - COST_LIQ_SIDE;
  D := DirPref;
  for K := 0 to 1 do
  begin
    NIdx := Idx + D;
    NM := Map[NIdx];
    if (NM = M_EMPTY) and (StepTimer > 0) and (NIdx = AntIdx) and ((MatFlags[Kind] and MF_DEADLY) <> 0) then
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
      if (Amt = 1) and (NM = M_EMPTY) and (Map[NIdx + 32] = M_EMPTY) then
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
  if (Kind <> M_LAVA) and (Amt >= 2) then
  begin
    R := NextRand;
    if (R and 1) = 0 then
    begin
      if (R and 2) <> 0 then D := 1 else D := -1;
      NIdx := Idx + D;
      NM := Map[NIdx];
      if ((NM and $0F) = Kind) and (LiquidAmount(NM) = Amt - 1) then
      begin
        SetCell(Idx, MakeLiquid(Kind, Amt - 1, False));
        SetCell(NIdx, MakeLiquid(Kind, Amt, False));
        Exit;
      end;
    end;
  end;

  // 4. Idle-only polish: shimmer on settled 100% liquids; slow evaporation on 1-unit puddles
  if not IsIdle then Exit;
  if (Amt = 4) and (Idx <> AntIdx) then
  begin
    R := NextRand;
    if (R and 15) = 0 then
    begin
      Budget := Budget - COST_DRAW;
      DrawTile(MapOX + (Idx and 31), MapOY + (Idx shr 5),
               Integer(MatBaseTile[Kind]) + 8 + ((R shr 4) and 3));
    end;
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
  Budget := Budget + SIM_BUDGET;
  Idx := ScanIdx;
  if ((Sweep xor (Sweep shr 1)) and 1) = 0 then DirPref := 1 else DirPref := -1;

  while Budget > 0 do
  begin
    M := Map[Idx];
    if (M and F_MOVED) <> 0 then
    begin
      Map[Idx] := Byte(M and $7F);
      Budget := Budget - COST_STATIC;
    end
    else
    begin
      SK := MatStepKind[M and $0F];
      if SK = SK_NONE then
        Budget := Budget - COST_STATIC
      else
      begin
        ScanIdx := Idx;
        Budget := Budget - COST_CHECK;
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
        Sweep := Sweep + 1;
        if IdleSweeps < 2 then IdleSweeps := IdleSweeps + 1;
        IsIdle := IdleSweeps >= 2;
        if ((Sweep xor (Sweep shr 1)) and 1) = 0 then DirPref := 1 else DirPref := -1;
      end;
    end;
  end;

  ScanIdx := Idx;
end;

// ****************************************************************************
// Player input & 4-way movement
// ****************************************************************************

procedure TryMoveAnt(Delta: Integer);
var
  OldIdx, NIdx, PushI, Target, TK, Dir: Integer;
begin
  if (State <> ST_PLAYING) or (AntIdx < 0) then Exit;
  FinishStep;

  if Delta = -32 then Dir := DIR_UP
  else if Delta = 1 then Dir := DIR_RIGHT
  else if Delta = 32 then Dir := DIR_DOWN
  else Dir := DIR_LEFT;

  OldIdx := AntIdx;
  if AntDir <> Dir then
  begin
    AntDir := Dir;
    DrawAnt;
  end;
  NIdx := OldIdx + Delta;
  Target := Map[NIdx];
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
    if Map[PushI] <> M_EMPTY then Exit;
    Map[PushI] := M_BOULDER;
    Map[NIdx] := M_EMPTY;
    DrawCell(PushI);
    TK := M_EMPTY;
  end;

  if (MatFlags[TK] and MF_DEADLY) <> 0 then
  begin
    KillAnt(NIdx, True, T_ANT_ACT_BASE + (AntDir shl 1));
    Exit;
  end;

  if (TK = M_DIRT) or (TK = M_SUGAR) then
    Map[NIdx] := M_EMPTY;

  AntIdx := NIdx;
  StepTimer := STEP_FRAMES;
  StepFrom := OldIdx;
  DrawTile(MapOX + (OldIdx and 31), MapOY + (OldIdx shr 5),
           T_ANT_STEP_BASE + (Dir shl 1));
  DrawTile(MapOX + (NIdx and 31), MapOY + (NIdx shr 5),
           T_ANT_STEP_BASE + (Dir shl 1) + 1);

  if TK = M_SUGAR then
  begin
    Sugar := Sugar + 1;
    if (Sugar = NeedSugar) and (ExitIdx >= 0) then
    begin
      Map[ExitIdx] := M_EXIT_OPEN;
      DrawCell(ExitIdx);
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

  if HasJoy then
  begin
    Joy := JoyState(0);
    Trg := Joy and not PrevJoy;
    PrevJoy := Joy;
    if (Trg and JoyFire) <> 0 then begin ReadAction := ACT_SWITCH; Exit; end;
    if (Trg and JoyStart) <> 0 then begin ReadAction := ACT_RETRY; Exit; end;
    if (Trg <> 0) or ((Frame and 3) = 0) then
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
  HasVSync := GetRefreshRate > 0;
  HasJoy := JoyCount > 0;
  PrevJoy := 0;
  LoadTiles;
  LoadTileFont(32, 32, 59, COL_WHITE);
  SetTileBorder(COL_BG);

  SideHud := TileCols >= 40;
  if SideHud then begin ViewW := VIS_W + 10; ViewH := VIS_H; end
  else begin ViewW := VIS_W; ViewH := VIS_H + 2; end;
  OriginX := (TileCols - ViewW) div 2;
  OriginY := (TileRows - ViewH) div 2;
  if OriginX < 0 then OriginX := 0;
  if OriginY < 0 then OriginY := 0;
  MapOX := OriginX - 1;
  if SideHud then MapOY := OriginY - 1 else MapOY := OriginY;

  LvPtr := LevelsBin;
  NumLevels := LvPtr^[0];
  if NumLevels < 1 then NumLevels := 1;

  LoadLevel(0);

  while True do
  begin
    if HasVSync then WaitVSync else Delay(20);
    Frame := Frame + 1;

    if StepTimer > 0 then
    begin
      StepTimer := StepTimer - 1;
      if StepTimer = 0 then
      begin
        DrawCell(StepFrom);
        DrawAnt;
      end;
    end;

    if DeathTimer > 0 then
    begin
      DeathTimer := DeathTimer - 1;
      if (DeathTimer and 3) = 0 then
      begin
        if (DeathTimer = 0) or ((DeathTimer and 4) = 0) then
          DrawCell(DeathIdx)
        else
          DrawTile(MapOX + (DeathIdx and 31), MapOY + (DeathIdx shr 5), DeathAntTile);
      end;
    end;

    Act := ReadAction;
    if Act = ACT_QUIT then Break;

    if State = ST_WON then
    begin
      if (Act = ACT_SWITCH) or (Act = ACT_NEXT) then
        LoadLevel((CurLevel + 1) mod NumLevels)
      else if Act = ACT_RETRY then
        LoadLevel(CurLevel)
      else if Act = ACT_PREV then
        LoadLevel((CurLevel + NumLevels - 1) mod NumLevels);
    end
    else if State = ST_LOST then
    begin
      if (Act = ACT_RETRY) or (Act = ACT_SWITCH) then
        LoadLevel(CurLevel)
      else if Act = ACT_NEXT then
        LoadLevel((CurLevel + 1) mod NumLevels)
      else if Act = ACT_PREV then
        LoadLevel((CurLevel + NumLevels - 1) mod NumLevels);
    end
    else
      case Act of
        ACT_LEFT:   TryMoveAnt(-1);
        ACT_RIGHT:  TryMoveAnt(1);
        ACT_UP:     TryMoveAnt(-32);
        ACT_DOWN:   TryMoveAnt(32);
        ACT_SWITCH:
          if AliveAnts > 1 then
            SelectNextAnt;
        ACT_RETRY:  LoadLevel(CurLevel);
        ACT_NEXT:   LoadLevel((CurLevel + 1) mod NumLevels);
        ACT_PREV:   LoadLevel((CurLevel + NumLevels - 1) mod NumLevels);
      end;

    SimBudget;
  end;

  DoneTiles;
end.
