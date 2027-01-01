// ****************************************************************************
//
//  ANTS - Subterranean tile puzzle MVP for PASTA/84 (IR4th)
//
//  Boulder Dash digging + falling-sand reactions (water, lava, acid, gas,
//  boulders) + switchable ant squad on a 32x22 logical / 30x20 visible grid.
//
// ****************************************************************************
program Ants;

{$I tiles.pas}
{$I joystick.pas}
{$L ants_art.ir4}

procedure LoadAntsTiles; external 'ants_load_tiles';
procedure ReadLevelMap(Lv: Integer; var Dst); external 'ants_read_level';
function MatTile(Mat: Integer): Integer; external 'ants_mat_tile';

const
  MAP_W       = 32;
  MAP_H       = 22;
  VIS_W       = 30;
  VIS_H       = 20;
  MAP_MAX_IDX = 703;
  NUM_LEVELS  = 1;
  MAX_LEVEL   = 0;

  LevelNeedSugar: array[0..MAX_LEVEL] of Byte = (4);
  LevelNeedAnts : array[0..MAX_LEVEL] of Byte = (1);

  // Palette indices matching tiles.tga
  COL_BG      = 0;
  COL_GREY    = 1;
  COL_ORANGE  = 2;
  COL_WHITE   = 3;
  COL_RED     = 4;
  COL_CYAN    = 5;
  COL_PURPLE  = 6;
  COL_GREEN   = 7;
  COL_BLUE    = 8;
  COL_YELLOW  = 9;

  // Base tile IDs (0..15 tiles.tga; 16..31 dirt/rock/gas/obsidian vars; 32..90 font;
  //                96..143 uniform 16-slot liquids; 144..163 ants)
  T_EMPTY         = 0;
  T_DIRT          = 1;
  T_ROCK          = 2;
  T_WALL          = 3;
  T_BOULDER       = 4;
  T_SUGAR         = 5;
  T_GAS           = 10;
  T_EXIT_CLOSED   = 11;
  T_EXIT_OPEN     = 12;
  T_BLAST         = 13;
  T_ANT_ACT       = 14;
  T_ANT_IDLE      = 15;
  T_DIRT_VAR      = 16;   // 16..19: 4 dirt variants
  T_ROCK_VAR      = 20;   // 20..23: 4 rock variants
  T_GAS_VAR       = 24;   // 24..27: 4 gas shimmer variants
  T_OBSIDIAN_VAR  = 28;   // 28..31: 4 obsidian variants
  T_LIQ_BASE      = 96;   // 96..111 water, 112..127 lava, 128..143 acid (+8..+11 shimmer)
  T_ANT_ACT_BASE  = 144;
  T_ANT_STEP_BASE = 152;
  T_ANT_IDLE_BASE = 160;

  DIR_UP    = 0;
  DIR_RIGHT = 1;
  DIR_DOWN  = 2;
  DIR_LEFT  = 3;

  STEP_FRAMES  = 4;
  DEATH_FRAMES = 24;

  // Material flag bits (high bits) + 8-aligned kind base (M and $F8) + 3 sub-state bits
  F_ACTIVE  = $80;  // stepped in SimBudget (M < F_ACTIVE skips static)
  F_SOLID   = $40;  // blocks ant movement
  F_DEADLY  = $20;  // kills ant on contact

  // Static soft ($00..$1F)
  M_EMPTY      = $00;
  M_DIRT       = $08;
  M_ANT        = $10;  // level-load spawn marker only (cleared to M_EMPTY in LoadLevel)

  // Static solid ($40..$5F)
  M_WALL       = $40;
  M_OBSIDIAN   = $48;  // indestructible (also used for the invisible perimeter)
  M_EXIT       = $50;
  M_ROCK       = $58;

  // Active non-deadly ($80..$9F)
  M_BOULDER    = $88;
  M_SUGAR      = $90;
  // Liquids: base + (amt-1) for settled (amt=1..4), + LIQ_FALL ($04) for falling blobs
  LIQ_FALL     = $04;
  M_WATER_BASE = $98;
  M_WATER      = $9B;

  // Active deadly ($A0..$BF); blasts stay at top ($B8..$BA) so M < ChildMat holds in BlastCross
  M_LAVA_BASE  = $A0;
  M_LAVA       = $A3;
  M_ACID_BASE  = $A8;
  M_ACID       = $AB;
  M_GAS        = $B0;
  M_BLAST1     = $B8;
  M_BLAST2     = $B9;
  M_BLAST3     = $BA;

  // Material kinds (0..5 = active movers, 6..12 = static/blast targets)
  K_GAS      = 0;
  K_BOULDER  = 1;
  K_SUGAR    = 2;
  K_WATER    = 3;
  K_LAVA     = 4;
  K_ACID     = 5;
  K_EMPTY    = 6;
  K_DIRT     = 7;
  K_WALL     = 8;
  K_EXIT     = 9;
  K_ROCK     = 10;
  K_BLAST    = 11;
  K_OBSIDIAN = 12;

  // Map (M shr 3) -> material kind
  KindTbl: array[0..31] of Byte = (
    K_EMPTY, K_DIRT, K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY,
    K_WALL, K_OBSIDIAN, K_EXIT, K_ROCK, K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY,
    K_EMPTY, K_BOULDER, K_SUGAR, K_WATER, K_LAVA, K_ACID, K_GAS, K_BLAST,
    K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY, K_EMPTY
  );

  // Directed contact outcomes in React[MoverKind * 16 + TargetKind]; >= $40 is direct target mat
  R_BLOCK   = 0;
  R_MOVE    = 1;
  R_SWAP    = 2;
  R_NEUTRAL = 3;
  R_CORRODE = 4;  // acid dissolves boulder (cost 2, randomized)
  R_ETCH    = 5;  // acid loosens rock -> boulder (cost 2, randomized)

  // Columns: GAS, BOULD, SUGAR, WATER, LAVA, ACID, EMPTY, DIRT, WALL, EXIT, ROCK, BLAST, OBSID, _, _, _
  React: array[0..95] of Byte = (
    // K_GAS
    0, 0, 0, R_SWAP, M_BLAST3, M_SUGAR, R_MOVE, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    // K_BOULDER
    R_SWAP, 0, 0, R_SWAP, R_SWAP, R_CORRODE, R_MOVE, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    // K_SUGAR
    R_SWAP, 0, 0, M_GAS, M_BLAST1, R_SWAP, R_MOVE, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    // K_WATER
    0, 0, M_GAS, 0, M_ROCK, R_NEUTRAL, R_MOVE, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    // K_LAVA
    M_BLAST3, 0, M_BLAST1, M_ROCK, 0, M_BLAST1, R_MOVE, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    // K_ACID
    M_SUGAR, R_CORRODE, 0, R_NEUTRAL, M_BLAST1, 0, R_MOVE, 0, 0, 0, R_ETCH, 0, 0, 0, 0, 0
  );

  // Per-liquid behavioral flags (indexed by Kind - K_WATER: 0=Water, 1=Lava, 2=Acid)
  LF_VISCOUS = 1;   // half speed, holds full depth on ledges
  LF_DIFFUSE = 2;   // random 1-step swap so shallow pools level flat
  LiqFlags: array[0..2] of Byte = (LF_DIFFUSE, LF_VISCOUS, LF_DIFFUSE);

  MAX_ANT_IDX = 2;
  AS_NONE     = 0;
  AS_ALIVE    = 1;
  AS_SAVED    = 2;
  AS_DEAD     = 3;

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

  SIM_BUDGET  = 72;
  COST_STATIC = 1;
  COST_CHECK  = 3;
  COST_MOVE   = 12;

var
  gOriginX   : Integer;
  gOriginY   : Integer;
  gMapOX     : Integer;
  gMapOY     : Integer;
  gSideHud   : Boolean;
  gHasVSync  : Boolean;
  gPrevJoy   : Integer;

  gMap       : array[0..MAP_MAX_IDX] of Byte;
  gDirty     : array[0..43] of Integer;

  gAntCount  : Integer;
  gActiveAnt : Integer;
  gAntIdx    : array[0..MAX_ANT_IDX] of Integer;
  gAntState  : array[0..MAX_ANT_IDX] of Byte;
  gAntDir    : array[0..MAX_ANT_IDX] of Byte;

  gStepTimer : Integer;
  gStepFrom  : Integer;
  gStepTo    : Integer;
  gStepDir   : Integer;

  gDeathTimer   : Integer;
  gDeathIdx     : Integer;
  gDeathAntTile : Integer;

  gCurLevel  : Integer;
  gSugar     : Integer;
  gNeedSugar : Integer;
  gSavedAnts : Integer;
  gNeedAnts  : Integer;
  gExitIdx   : Integer;
  gExitOpen  : Boolean;
  gState     : Integer;
  gFrame     : Integer;
  gSweep     : Integer;
  gScanIdx   : Integer;
  gScanRow   : Integer;
  gMaskLo    : Integer;
  gMaskHi    : Integer;
  gAct       : Integer;
  gW         : Integer;
  gH         : Integer;
  gRng       : Integer;

// ****************************************************************************
// Rendering & HUD
// ****************************************************************************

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

function CellHash(Idx: Integer): Integer;
var
  H: Integer;
begin
  H := Idx xor (Idx shr 5);
  H := (H + (H shl 3)) and $3FF;
  H := H xor (H shr 2);
  H := H + (H shl 1);
  CellHash := (H xor (H shr 4)) and 3;
end;

function IsLiquid(M: Integer): Boolean;
begin
  IsLiquid := (M >= M_WATER_BASE) and (M < M_GAS);
end;

function AntAt(Idx: Integer): Integer;
var
  A: Integer;
begin
  for A := 0 to gAntCount - 1 do
    if (gAntState[A] = AS_ALIVE) and (gAntIdx[A] = Idx) then
    begin
      AntAt := A;
      Exit;
    end;
  AntAt := -1;
end;

procedure DrawCell(Idx: Integer);
var
  M, T, A: Integer;
begin
  A := AntAt(Idx);
  if A >= 0 then
  begin
    if A = gActiveAnt then
    begin
      if (gStepTimer > 0) and (Idx = gStepTo) then
        T := T_ANT_STEP_BASE + (gStepDir shl 1) + 1
      else
        T := T_ANT_ACT_BASE + (Integer(gAntDir[A]) shl 1);
    end
    else
      T := T_ANT_IDLE_BASE + Integer(gAntDir[A]);
    DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5), T);
    Exit;
  end;
  if (gStepTimer > 0) and (Idx = gStepFrom) then
  begin
    DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5),
             T_ANT_STEP_BASE + (gStepDir shl 1));
    Exit;
  end;

  M := gMap[Idx];
  if (M = M_EXIT) and gExitOpen then
    T := T_EXIT_OPEN
  else if M = M_DIRT then
    T := T_DIRT_VAR + CellHash(Idx)
  else if M = M_ROCK then
    T := T_ROCK_VAR + CellHash(Idx)
  else if M = M_OBSIDIAN then
    T := T_OBSIDIAN_VAR + CellHash(Idx)
  else if M = M_GAS then
    T := T_GAS_VAR + CellHash(Idx)
  else if IsLiquid(M) and ((M and 7) = 3) then
    T := T_LIQ_BASE + ((Integer(KindTbl[M shr 3]) - K_WATER) shl 4) + 8 + CellHash(Idx)
  else
    T := MatTile(M);
  DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5), T);
end;

procedure FinishStep;
begin
  if gStepTimer <= 0 then Exit;
  gStepTimer := 0;
  DrawCell(gStepFrom);
  DrawCell(gStepTo);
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
    DrawTile(gOriginX + SX, gOriginY, T_ANT_ACT);
    PrintText(SX + 2, 0, 'ANTS');

    Ch[1] := Chr(49 + gCurLevel);
    PrintText(SX, 2, 'CAVE ');
    PrintText(SX + 5, 2, Ch);

    DrawTile(gOriginX + SX, gOriginY + 4, T_SUGAR);
    PrintRatio(SX + 2, 4, gSugar, gNeedSugar);

    DrawTile(gOriginX + SX, gOriginY + 6, T_EXIT_OPEN);
    PrintRatio(SX + 2, 6, gSavedAnts, gNeedAnts);

    Ch[1] := Chr(49 + gActiveAnt);
    PrintText(SX, 8, 'ANT  ');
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
    Ch[1] := Chr(49 + gActiveAnt);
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
  K, TryA, OldA: Integer;
begin
  FinishStep;
  OldA := gActiveAnt;
  for K := 1 to gAntCount do
  begin
    TryA := (gActiveAnt + K) mod gAntCount;
    if gAntState[TryA] = AS_ALIVE then
    begin
      gActiveAnt := TryA;
      if gAntState[OldA] = AS_ALIVE then DrawCell(gAntIdx[OldA]);
      DrawCell(gAntIdx[TryA]);
      Exit;
    end;
  end;
end;

procedure KillAnt(A, DeathIdx: Integer);
var
  I, C: Integer;
begin
  if gAntState[A] <> AS_ALIVE then Exit;
  if (gStepTimer > 0) and (A = gActiveAnt) then FinishStep;
  if gDeathTimer > 0 then DrawCell(gDeathIdx);
  gDeathIdx := DeathIdx;
  if A = gActiveAnt then
    gDeathAntTile := T_ANT_ACT_BASE + (Integer(gAntDir[A]) shl 1)
  else
    gDeathAntTile := T_ANT_IDLE_BASE + Integer(gAntDir[A]);
  gDeathTimer := DEATH_FRAMES;

  gAntState[A] := AS_DEAD;
  DrawCell(gAntIdx[A]);

  C := gSavedAnts;
  for I := 0 to gAntCount - 1 do
    if gAntState[I] = AS_ALIVE then C := C + 1;
  if (gState = ST_PLAYING) and (C < gNeedAnts) then
    gState := ST_LOST
  else if A = gActiveAnt then
    SelectNextAnt;
  DrawHud;
end;

procedure SaveAnt(A: Integer);
begin
  if gAntState[A] <> AS_ALIVE then Exit;
  if (gStepTimer > 0) and (A = gActiveAnt) then FinishStep;
  gAntState[A] := AS_SAVED;
  DrawCell(gAntIdx[A]);
  gSavedAnts := gSavedAnts + 1;
  if gSavedAnts >= gNeedAnts then
    gState := ST_WON
  else if A = gActiveAnt then
    SelectNextAnt;
  DrawHud;
end;

procedure LoadLevel(Lv: Integer);
var
  Idx, X, Y, A, M: Integer;
begin
  gCurLevel := Lv;
  gNeedSugar := LevelNeedSugar[Lv];
  gNeedAnts := LevelNeedAnts[Lv];
  gSugar := 0;
  gSavedAnts := 0;
  gExitIdx := -1;
  gExitOpen := gNeedSugar = 0;
  gState := ST_PLAYING;
  gFrame := 0;
  gSweep := 0;
  gRng := $5A3C;
  gScanIdx := 33;
  gScanRow := 2;
  gMaskLo := 7;
  gMaskHi := 0;
  gAntCount := 0;
  gActiveAnt := 0;
  gStepTimer := 0;
  gDeathTimer := 0;
  FillChar(gDirty, SizeOf(gDirty), 0);
  for A := 0 to MAX_ANT_IDX do
  begin
    gAntState[A] := AS_NONE;
    gAntDir[A] := DIR_RIGHT;
  end;

  ReadLevelMap(Lv, gMap);
  for X := 0 to 31 do
  begin
    gMap[X] := M_OBSIDIAN;
    gMap[672 + X] := M_OBSIDIAN;
  end;
  for Y := 1 to 20 do
  begin
    gMap[Y shl 5] := M_OBSIDIAN;
    gMap[(Y shl 5) + 31] := M_OBSIDIAN;
  end;
  for Idx := 33 to 670 do
  begin
    M := gMap[Idx];
    if M = M_EXIT then
      gExitIdx := Idx
    else if M = M_ANT then
    begin
      gMap[Idx] := M_EMPTY;
      gAntIdx[gAntCount] := Idx;
      gAntState[gAntCount] := AS_ALIVE;
      gAntCount := gAntCount + 1;
    end;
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
  DrawHud;
end;

// ****************************************************************************
// Cellular-automata physics (budgeted linear cursor + touched bitmask)
// ****************************************************************************

function LiqAmt(M: Integer): Integer;
begin
  LiqAmt := (M and 3) + 1;
end;

function MakeLiq(Base, Amt: Integer; Falling: Boolean): Integer;
begin
  if Amt <= 0 then
    MakeLiq := M_EMPTY
  else
  begin
    if Amt > 4 then Amt := 4;
    if Falling then
      MakeLiq := Base + (Amt - 1) + LIQ_FALL
    else
      MakeLiq := Base + (Amt - 1);
  end;
end;

procedure SetCell(Idx, Mat: Integer);
var
  OldM, A: Integer;
begin
  OldM := gMap[Idx];
  A := AntAt(Idx);
  if A >= 0 then
  begin
    if Mat = M_SUGAR then
    begin
      gMap[Idx] := M_EMPTY;
      gSugar := gSugar + 1;
      if (not gExitOpen) and (gSugar >= gNeedSugar) then
      begin
        gExitOpen := True;
        if gExitIdx >= 0 then DrawCell(gExitIdx);
      end;
      DrawHud;
      DrawCell(Idx);
      Exit;
    end;
    gMap[Idx] := Byte(Mat);
    if (Mat = M_BOULDER) or ((Mat and (F_DEADLY or F_SOLID)) <> 0) then
      KillAnt(A, Idx)
    else
      DrawCell(Idx);
    Exit;
  end;

  if OldM = M_EXIT then
  begin
    gExitIdx := -1;
    if gState = ST_PLAYING then gState := ST_LOST;
    DrawHud;
  end;

  gMap[Idx] := Byte(Mat);
  DrawCell(Idx);
end;

procedure MoveTo(I1, I2, Mat: Integer);
begin
  gMap[I1] := M_EMPTY;
  DrawCell(I1);
  SetCell(I2, Mat);
end;

// Apply table-driven contact outcome for Mover (at Idx) entering NIdx.
function TryReact(Idx, NIdx, Mover: Integer; AllowSwap: Boolean): Boolean;
var
  NM, R, Diff, Amt: Integer;
begin
  NM := gMap[NIdx];
  R := React[(Integer(KindTbl[Mover shr 3]) shl 4) or Integer(KindTbl[NM shr 3])];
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
    if IsLiquid(NM) then NM := NM and (not LIQ_FALL);
    SetCell(Idx, NM);
    SetCell(NIdx, Mover);
    TryReact := True;
    Exit;
  end;
  if R = R_NEUTRAL then
  begin
    Diff := LiqAmt(Mover) - LiqAmt(NM);
    gMap[Idx] := M_EMPTY;
    DrawCell(Idx);
    if Diff > 0 then
      SetCell(NIdx, MakeLiq(Mover and $F8, Diff, (Mover and LIQ_FALL) <> 0))
    else if Diff < 0 then
      SetCell(NIdx, MakeLiq(NM and $F8, -Diff, False))
    else
      SetCell(NIdx, M_EMPTY);
    TryReact := True;
    Exit;
  end;
  if R = R_CORRODE then
  begin
    if (Mover and $F8) = M_ACID_BASE then
    begin
      Amt := LiqAmt(Mover);
      if (Amt < 2) or ((NextRand and 3) <> 0) then
      begin
        TryReact := False;
        Exit;
      end;
      gMap[Idx] := M_EMPTY;
      DrawCell(Idx);
      SetCell(NIdx, MakeLiq(M_ACID_BASE, Amt - 2, (Mover and LIQ_FALL) <> 0));
    end
    else
    begin
      Amt := LiqAmt(NM);
      if Amt >= 2 then
      begin
        if (NextRand and 3) <> 0 then
        begin
          TryReact := False;
          Exit;
        end;
        gMap[Idx] := M_EMPTY;
        DrawCell(Idx);
        SetCell(NIdx, MakeLiq(M_ACID_BASE, Amt - 2, False));
      end
      else
      begin
        SetCell(Idx, MakeLiq(M_ACID_BASE, Amt, False));
        SetCell(NIdx, Mover);
      end;
    end;
    TryReact := True;
    Exit;
  end;
  if R = R_ETCH then
  begin
    Amt := LiqAmt(Mover);
    if (Amt < 2) or ((NextRand and 3) <> 0) then
    begin
      TryReact := False;
      Exit;
    end;
    SetCell(Idx, MakeLiq(M_ACID_BASE, Amt - 2, False));
    SetCell(NIdx, M_BOULDER);
    TryReact := True;
    Exit;
  end;
  // Direct material transformation (M_ROCK, M_BLAST1, M_BLAST3)
  gMap[Idx] := M_EMPTY;
  DrawCell(Idx);
  SetCell(NIdx, R);
  TryReact := True;
end;

procedure BlastCross(Idx, ChildMat: Integer);
var
  K, NIdx, M: Integer;
begin
  for K := 0 to 3 do
  begin
    if K = 0 then NIdx := Idx - 32
    else if K = 1 then NIdx := Idx + 32
    else if K = 2 then NIdx := Idx - 1
    else NIdx := Idx + 1;
    M := gMap[NIdx];
    if (M <> M_ROCK) and (M <> M_OBSIDIAN) and (M < ChildMat) then
      SetCell(NIdx, ChildMat);
  end;
end;

// Returns 0=none, 1=same row, 2=down row (+32)
function StepBoulderOrSugar(Idx, M, DirPref: Integer): Integer;
var
  Below, DownI, SideI, D, K: Integer;
begin
  StepBoulderOrSugar := 0;
  DownI := Idx + 32;
  if TryReact(Idx, DownI, M, True) then
  begin
    StepBoulderOrSugar := 2;
    Exit;
  end;

  Below := gMap[DownI];
  if (Below = M_BOULDER) or (Below = M_SUGAR) then
  begin
    D := DirPref;
    for K := 0 to 1 do
    begin
      SideI := Idx + D;
      if (gMap[SideI] = M_EMPTY) and
         ((gMap[SideI + 32] = M_EMPTY) or (gMap[SideI + 32] = M_GAS)) then
      begin
        MoveTo(Idx, SideI, M);
        StepBoulderOrSugar := 1;
        Exit;
      end;
      D := -D;
    end;
  end;
end;

// Try moving liquid at Idx vertically/diagonally into NIdx (falling).
function FallLiquidInto(Idx, NIdx, Base, Amt: Integer): Boolean;
var
  NM, NAmt, Room: Integer;
begin
  NM := gMap[NIdx];
  if (NM and $F8) = Base then
  begin
    NAmt := LiqAmt(NM);
    if NAmt < 4 then
    begin
      Room := 4 - NAmt;
      if Amt <= Room then
      begin
        gMap[Idx] := M_EMPTY;
        DrawCell(Idx);
        SetCell(NIdx, MakeLiq(Base, NAmt + Amt, (NM and LIQ_FALL) <> 0));
      end
      else
      begin
        SetCell(Idx, MakeLiq(Base, Amt - Room, False));
        SetCell(NIdx, MakeLiq(Base, 4, (NM and LIQ_FALL) <> 0));
      end;
      FallLiquidInto := True;
      Exit;
    end;
    FallLiquidInto := False;
    Exit;
  end;
  FallLiquidInto := TryReact(Idx, NIdx, MakeLiq(Base, Amt, True), False);
end;

// Returns 0=none, 1=same row, 3=up row (-32)
function StepGas(Idx, DirPref: Integer): Integer;
var
  K, D, NIdx, NM, R: Integer;
begin
  StepGas := 0;
  if (gSweep and 1) <> 0 then Exit;
  NIdx := Idx - 32;
  if TryReact(Idx, NIdx, M_GAS, True) then
  begin
    StepGas := 3;
    Exit;
  end;
  NM := gMap[NIdx];
  if (NM = M_GAS) and (gMap[NIdx - 32] = M_EMPTY) then Exit;

  D := DirPref;
  for K := 0 to 1 do
  begin
    if TryReact(Idx, Idx + D, M_GAS, False) then
    begin
      StepGas := 1;
      Exit;
    end;
    D := -D;
  end;

  // Low-frequency shimmer on settled gas
  R := NextRand;
  if (R and 15) = 0 then
    DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5),
             T_GAS_VAR + ((R shr 4) and 3));
end;

// Returns 0=none, 1=same row, 2=down row (+32)
function StepLiquid(Idx, M, DirPref: Integer): Integer;
var
  Base, LiqIdx, Flags, Amt, K, D, NIdx, NM, NAmt, Give, R: Integer;
  WasFall: Boolean;
begin
  StepLiquid := 0;
  Base := M and $F8;
  LiqIdx := Integer(KindTbl[M shr 3]) - K_WATER;
  Flags := LiqFlags[LiqIdx];
  if ((Flags and LF_VISCOUS) <> 0) and ((gSweep and 1) <> 0) then Exit;

  Amt := LiqAmt(M);
  WasFall := (M and LIQ_FALL) <> 0;

  // 1. Vertical fall / merge / contact reaction
  NIdx := Idx + 32;
  if FallLiquidInto(Idx, NIdx, Base, Amt) then
  begin
    StepLiquid := 2;
    Exit;
  end;

  // Stay in waterfall stream while cell directly below is still falling
  NM := gMap[NIdx];
  if ((NM and $F8) = Base) and ((NM and LIQ_FALL) <> 0) then
  begin
    if not WasFall then
    begin
      gMap[Idx] := Byte(MakeLiq(Base, Amt, True));
      DrawCell(Idx);
    end;
    Exit;
  end;

  // Just landed: flatten from falling blob to settled pool tile
  if WasFall then
  begin
    gMap[Idx] := Byte(MakeLiq(Base, Amt, False));
    DrawCell(Idx);
  end;

  // 2. Sideways equalization (empty = 0) and contact reactions
  D := DirPref;
  for K := 0 to 1 do
  begin
    NIdx := Idx + D;
    NM := gMap[NIdx];
    if (NM = M_EMPTY) or ((NM and $F8) = Base) then
    begin
      if NM = M_EMPTY then NAmt := 0 else NAmt := LiqAmt(NM);
      if Amt >= NAmt + 2 then
      begin
        Give := (Amt - NAmt) shr 1;
        SetCell(Idx, MakeLiq(Base, Amt - Give, False));
        SetCell(NIdx, MakeLiq(Base, NAmt + Give, False));
        StepLiquid := 1;
        Exit;
      end;
      // 1-unit puddle steps orthogonally off a ledge (falls straight down next sweep)
      if (Amt = 1) and (NM = M_EMPTY) and (gMap[NIdx + 32] = M_EMPTY) then
      begin
        MoveTo(Idx, NIdx, MakeLiq(Base, 1, False));
        StepLiquid := 1;
        Exit;
      end;
    end
    else if TryReact(Idx, NIdx, MakeLiq(Base, Amt, False), False) then
    begin
      StepLiquid := 1;
      Exit;
    end;
    D := -D;
  end;

  // 3. Random 1-step swap for non-viscous liquids so shallow pools diffuse flat
  if ((Flags and LF_DIFFUSE) <> 0) and (Amt >= 2) then
  begin
    R := NextRand;
    if (R and 1) = 0 then
    begin
      if (R and 2) <> 0 then D := 1 else D := -1;
      NIdx := Idx + D;
      NM := gMap[NIdx];
      if ((NM and $F8) = Base) and (LiqAmt(NM) = Amt - 1) then
      begin
        SetCell(Idx, MakeLiq(Base, Amt - 1, False));
        SetCell(NIdx, MakeLiq(Base, Amt, False));
        StepLiquid := 1;
        Exit;
      end;
    end;
  end;

  // 4. Shimmer on settled 100% liquids; slow evaporation on thin 1-unit puddles
  if (Amt = 4) and (AntAt(Idx) < 0) and ((gStepTimer = 0) or (Idx <> gStepFrom)) then
  begin
    R := NextRand;
    if (R and 15) = 0 then
      DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5),
               T_LIQ_BASE + (LiqIdx shl 4) + 8 + ((R shr 4) and 3));
  end
  else if Amt = 1 then
  begin
    if (NextRand and 31) = 0 then
    begin
      SetCell(Idx, M_EMPTY);
      StepLiquid := 1;
    end;
  end;
end;

procedure MarkDirtyRow(RowW, MaskLo, MaskHi: Integer);
begin
  gDirty[RowW] := gDirty[RowW] or MaskLo;
  gDirty[RowW + 1] := gDirty[RowW + 1] or MaskHi;
end;

procedure SimBudget(Budget: Integer);
var
  B, Idx, RowW, MaskLo, MaskHi, DirPref, M, Lo, Hi, Act: Integer;
begin
  B := Budget;
  Idx := gScanIdx;
  RowW := gScanRow;
  MaskLo := gMaskLo;
  MaskHi := gMaskHi;
  if (gSweep and 1) = 0 then DirPref := 1 else DirPref := -1;

  while B > 0 do
  begin
    M := gMap[Idx];
    if M < F_ACTIVE then
      B := B - COST_STATIC
    else
    begin
      Lo := gDirty[RowW];
      Hi := gDirty[RowW + 1];
      if M = M_GAS then
      begin
        Lo := Lo or gDirty[RowW - 2];
        Hi := Hi or gDirty[RowW - 1];
      end
      else if M < M_BLAST1 then
      begin
        Lo := Lo or gDirty[RowW + 2];
        Hi := Hi or gDirty[RowW + 3];
      end;

      if ((Lo and MaskLo) or (Hi and MaskHi)) <> 0 then
        B := B - COST_STATIC
      else
      begin
        Act := 0;
        if M = M_GAS then
          Act := StepGas(Idx, DirPref)
        else if M <= M_SUGAR then
          Act := StepBoulderOrSugar(Idx, M, DirPref)
        else if M < M_BLAST1 then
          Act := StepLiquid(Idx, M, DirPref)
        else if M = M_BLAST1 then
        begin
          gMap[Idx] := M_EMPTY;
          DrawCell(Idx);
          B := B - COST_MOVE;
          Act := -1;
        end
        else if M = M_BLAST2 then
        begin
          BlastCross(Idx, M_BLAST1);
          gMap[Idx] := M_EMPTY;
          DrawCell(Idx);
          Act := 4;
        end
        else
        begin
          BlastCross(Idx, M_BLAST2);
          gMap[Idx] := M_BLAST1;
          Act := 4;
        end;

        if Act > 0 then
        begin
          MarkDirtyRow(RowW, MaskLo, MaskHi);
          if (Act = 2) or (Act = 4) then
            MarkDirtyRow(RowW + 2, MaskLo, MaskHi);
          if (Act = 3) or (Act = 4) then
            MarkDirtyRow(RowW - 2, MaskLo, MaskHi);
          B := B - COST_MOVE;
        end
        else if Act = 0 then
          B := B - COST_CHECK;
      end;
    end;

    Idx := Idx + 1;
    if (Idx and 31) = 31 then
    begin
      Idx := Idx + 2;
      RowW := RowW + 2;
      MaskLo := 7;
      MaskHi := 0;
      if Idx > 670 then
      begin
        Idx := 33;
        RowW := 2;
        FillChar(gDirty, SizeOf(gDirty), 0);
        gSweep := gSweep + 1;
        if (gSweep and 1) = 0 then DirPref := 1 else DirPref := -1;
      end;
    end
    else
    begin
      MaskHi := MaskHi shl 1;
      if MaskLo < 0 then MaskHi := MaskHi or 1;
      MaskLo := MaskLo shl 1;
    end;
  end;

  gScanIdx := Idx;
  gScanRow := RowW;
  gMaskLo := MaskLo;
  gMaskHi := MaskHi;
end;

// ****************************************************************************
// Player input & 4-way movement
// ****************************************************************************

procedure TryMoveAnt(Delta: Integer);
var
  A, OldIdx, NIdx, PushI, Target, Dir: Integer;
begin
  if gState <> ST_PLAYING then Exit;
  A := gActiveAnt;
  if gAntState[A] <> AS_ALIVE then Exit;
  FinishStep;

  if Delta = -32 then Dir := DIR_UP
  else if Delta = 1 then Dir := DIR_RIGHT
  else if Delta = 32 then Dir := DIR_DOWN
  else Dir := DIR_LEFT;

  OldIdx := gAntIdx[A];
  if gAntDir[A] <> Byte(Dir) then
  begin
    gAntDir[A] := Byte(Dir);
    DrawCell(OldIdx);
  end;
  NIdx := OldIdx + Delta;
  Target := gMap[NIdx];

  if (Target = M_EXIT) and gExitOpen then
  begin
    SaveAnt(A);
    Exit;
  end;
  if ((Target and F_SOLID) <> 0) or (AntAt(NIdx) >= 0) then Exit;

  if Target = M_BOULDER then
  begin
    if (Delta <> -1) and (Delta <> 1) then Exit;
    PushI := NIdx + Delta;
    if (gMap[PushI] <> M_EMPTY) or (AntAt(PushI) >= 0) then Exit;
    gMap[PushI] := M_BOULDER;
    gMap[NIdx] := M_EMPTY;
    DrawCell(PushI);
    Target := M_EMPTY;
  end;

  if (Target and F_DEADLY) <> 0 then
  begin
    KillAnt(A, NIdx);
    Exit;
  end;

  if (Target = M_DIRT) or (Target = M_SUGAR) then
    gMap[NIdx] := M_EMPTY;

  gAntIdx[A] := NIdx;
  gStepTimer := STEP_FRAMES;
  gStepFrom := OldIdx;
  gStepTo := NIdx;
  gStepDir := Dir;
  DrawTile(gMapOX + (OldIdx and 31), gMapOY + (OldIdx shr 5),
           T_ANT_STEP_BASE + (Dir shl 1));
  DrawTile(gMapOX + (NIdx and 31), gMapOY + (NIdx shr 5),
           T_ANT_STEP_BASE + (Dir shl 1) + 1);

  if Target = M_SUGAR then
  begin
    gSugar := gSugar + 1;
    if (not gExitOpen) and (gSugar >= gNeedSugar) then
    begin
      gExitOpen := True;
      if gExitIdx >= 0 then DrawCell(gExitIdx);
    end;
    DrawHud;
  end;
end;

function ReadAction: Integer;
var
  Ch: Char;
  Ext: Byte;
  Joy, Trg: Integer;
begin
  ReadAction := ACT_NONE;

  if JoyCount > 0 then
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
  InitTiles;
  gHasVSync := GetRefreshRate > 0;
  gPrevJoy := 0;
  LoadAntsTiles;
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
        DrawCell(gStepTo);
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
        LoadLevel((gCurLevel + 1) mod NUM_LEVELS)
      else if gAct = ACT_RETRY then
        LoadLevel(gCurLevel)
      else if gAct = ACT_PREV then
        LoadLevel((gCurLevel + NUM_LEVELS - 1) mod NUM_LEVELS);
    end
    else if gState = ST_LOST then
    begin
      if (gAct = ACT_RETRY) or (gAct = ACT_SWITCH) then
        LoadLevel(gCurLevel)
      else if gAct = ACT_NEXT then
        LoadLevel((gCurLevel + 1) mod NUM_LEVELS)
      else if gAct = ACT_PREV then
        LoadLevel((gCurLevel + NUM_LEVELS - 1) mod NUM_LEVELS);
    end
    else
      case gAct of
        ACT_LEFT:   TryMoveAnt(-1);
        ACT_RIGHT:  TryMoveAnt(1);
        ACT_UP:     TryMoveAnt(-32);
        ACT_DOWN:   TryMoveAnt(32);
        ACT_SWITCH:
          if gAntCount > 1 then
          begin
            SelectNextAnt;
            DrawHud;
          end;
        ACT_RETRY:  LoadLevel(gCurLevel);
        ACT_NEXT:   LoadLevel((gCurLevel + 1) mod NUM_LEVELS);
        ACT_PREV:   LoadLevel((gCurLevel + NUM_LEVELS - 1) mod NUM_LEVELS);
      end;

    SimBudget(SIM_BUDGET);
  end;

  DoneTiles;
end.
