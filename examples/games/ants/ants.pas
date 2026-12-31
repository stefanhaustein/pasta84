// ****************************************************************************
//
//  ANTS - Subterranean tile puzzle MVP for PASTA/84 (IR4th)
//
//  Boulder Dash digging + falling-sand reactions (water, lava, gas, boulders)
//  + switchable ant squad on a 32x22 logical / 30x20 visible 8x8 tile grid.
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
  LevelNeedAnts : array[0..MAX_LEVEL] of Byte = (2);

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

  // Tile IDs in tiles.tga (16 frames)
  T_EMPTY       = 0;
  T_DIRT        = 1;
  T_STEEL       = 2;
  T_WALL        = 3;
  T_BOULDER     = 4;
  T_SUGAR       = 5;
  T_WATER       = 6;
  T_WATER_HALF  = 7;
  T_LAVA        = 8;
  T_LAVA_HALF   = 9;
  T_GAS         = 10;
  T_EXIT_CLOSED = 11;
  T_EXIT_OPEN   = 12;
  T_BLAST       = 13;
  T_ANT_ACT     = 14;
  T_ANT_IDLE    = 15;

  // Material flag bits (high bits) + per-combo variation (low bits)
  F_ACTIVE  = $80;  // stepped in SimBudget (M < F_ACTIVE skips static)
  F_SOLID   = $40;  // blocks ant movement
  F_DEADLY  = $20;  // kills ant on contact

  // Static soft ($00..$1F)
  M_EMPTY      = $00;
  M_DIRT       = $01;

  // Static solid ($40..$5F)
  M_WALL       = $40;
  M_ANT        = $41;
  M_EXIT       = $42;
  M_STEEL      = $43;

  // Active ($80..$9F); liquids use even=full, odd=half
  M_GAS        = $80;
  M_BOULDER    = $81;
  M_SUGAR      = $82;
  M_WATER      = $84;
  M_WATER_HALF = $85;

  // Active deadly ($A0..$BF)
  M_LAVA       = $A0;
  M_LAVA_HALF  = $A1;
  M_BLAST1     = $A2;
  M_BLAST2     = $A3;
  M_BLAST3     = $A4;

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

// ****************************************************************************
// Rendering & HUD
// ****************************************************************************

procedure PrintRatio(Col, Row, A, B, Fg: Integer);
var
  S: String[3];
begin
  SetLength(S, 3);
  S[1] := Chr(48 + A);
  S[2] := '/';
  S[3] := Chr(48 + B);
  TileText(gOriginX + Col, gOriginY + Row, S, Fg);
end;

procedure DrawCell(Idx: Integer);
var
  M, T: Integer;
begin
  M := gMap[Idx];
  if M = M_ANT then
  begin
    if Idx = gAntIdx[gActiveAnt] then T := T_ANT_ACT else T := T_ANT_IDLE;
  end
  else if (M = M_EXIT) and gExitOpen then
    T := T_EXIT_OPEN
  else
    T := MatTile(M);
  DrawTile(gMapOX + (Idx and 31), gMapOY + (Idx shr 5), T);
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
    TileText(gOriginX + SX + 2, gOriginY, 'ANTS', COL_YELLOW);

    Ch[1] := Chr(49 + gCurLevel);
    TileText(gOriginX + SX, gOriginY + 2, 'CAVE ', COL_CYAN);
    TileText(gOriginX + SX + 5, gOriginY + 2, Ch, COL_YELLOW);

    DrawTile(gOriginX + SX, gOriginY + 4, T_SUGAR);
    PrintRatio(SX + 2, 4, gSugar, gNeedSugar, COL_WHITE);

    DrawTile(gOriginX + SX, gOriginY + 6, T_EXIT_OPEN);
    PrintRatio(SX + 2, 6, gSavedAnts, gNeedAnts, COL_CYAN);

    Ch[1] := Chr(49 + gActiveAnt);
    TileText(gOriginX + SX, gOriginY + 8, 'ANT  ', COL_CYAN);
    TileText(gOriginX + SX + 5, gOriginY + 8, Ch, COL_YELLOW);

    if gState = ST_WON then
      TileText(gOriginX + SX, gOriginY + 10, 'WIN! SPC', COL_GREEN)
    else if gState = ST_LOST then
      TileText(gOriginX + SX, gOriginY + 10, 'FAIL! R ', COL_RED)
    else
      TileText(gOriginX + SX, gOriginY + 10, '        ', COL_BG);

    TileText(gOriginX + SX, gOriginY + 14, 'TAB:ANT ', COL_WHITE);
    TileText(gOriginX + SX, gOriginY + 15, 'R:RETRY ', COL_CYAN);
    TileText(gOriginX + SX, gOriginY + 16, 'N/B:CAVE', COL_CYAN);
    TileText(gOriginX + SX, gOriginY + 17, 'Q:QUIT  ', COL_CYAN);
  end
  else
  begin
    Ch[1] := Chr(49 + gCurLevel);
    TileText(gOriginX, gOriginY, 'CAVE ', COL_YELLOW);
    TileText(gOriginX + 5, gOriginY, Ch, COL_YELLOW);
    TileText(gOriginX + 8, gOriginY, 'S:', COL_WHITE);
    PrintRatio(10, 0, gSugar, gNeedSugar, COL_WHITE);
    TileText(gOriginX + 15, gOriginY, 'A:', COL_CYAN);
    PrintRatio(17, 0, gSavedAnts, gNeedAnts, COL_CYAN);
    Ch[1] := Chr(49 + gActiveAnt);
    TileText(gOriginX + 22, gOriginY, 'ANT:', COL_CYAN);
    TileText(gOriginX + 26, gOriginY, Ch, COL_YELLOW);

    if gState = ST_WON then
      TileText(gOriginX, gOriginY + VIS_H + 1, 'WIN! SPACE:NEXT  R:RETRY     ', COL_GREEN)
    else if gState = ST_LOST then
      TileText(gOriginX, gOriginY + VIS_H + 1, 'FAILED! R:RETRY  N:NEXT      ', COL_RED)
    else
      TileText(gOriginX, gOriginY + VIS_H + 1, 'TAB:ANT R:RETRY N:NEXT Q:QUIT', COL_WHITE);
  end;
end;

// ****************************************************************************
// Level state & ant helpers
// ****************************************************************************

procedure SelectNextAnt;
var
  K, TryA, OldA: Integer;
begin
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

procedure KillAnt(A: Integer);
var
  I, C, Idx: Integer;
begin
  if gAntState[A] <> AS_ALIVE then Exit;
  gAntState[A] := AS_DEAD;
  Idx := gAntIdx[A];
  if gMap[Idx] = M_ANT then
  begin
    gMap[Idx] := M_EMPTY;
    DrawCell(Idx);
  end;

  C := gSavedAnts;
  for I := 0 to gAntCount - 1 do
    if gAntState[I] = AS_ALIVE then C := C + 1;
  if C < gNeedAnts then
    gState := ST_LOST
  else if A = gActiveAnt then
    SelectNextAnt;
  DrawHud;
end;

procedure SaveAnt(A: Integer);
begin
  if gAntState[A] <> AS_ALIVE then Exit;
  gAntState[A] := AS_SAVED;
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
  gScanIdx := 33;
  gScanRow := 2;
  gMaskLo := 7;
  gMaskHi := 0;
  gAntCount := 0;
  gActiveAnt := 0;
  FillChar(gDirty, SizeOf(gDirty), 0);
  for A := 0 to MAX_ANT_IDX do
    gAntState[A] := AS_NONE;

  ReadLevelMap(Lv, gMap);
  for Idx := 33 to 670 do
  begin
    M := gMap[Idx];
    if M = M_EXIT then
      gExitIdx := Idx
    else if M = M_ANT then
    begin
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

function IsWater(M: Integer): Boolean;
begin
  IsWater := (M and $FE) = M_WATER;
end;

function IsLava(M: Integer): Boolean;
begin
  IsLava := (M and $FE) = M_LAVA;
end;

procedure SetCell(Idx, Mat: Integer);
var
  OldM, A: Integer;
begin
  OldM := gMap[Idx];
  if OldM = M_ANT then
  begin
    if Mat = M_SUGAR then
    begin
      gSugar := gSugar + 1;
      if (not gExitOpen) and (gSugar >= gNeedSugar) then
      begin
        gExitOpen := True;
        if gExitIdx >= 0 then DrawCell(gExitIdx);
      end;
      DrawHud;
      Exit;
    end;
    if (Mat = M_BOULDER) or ((Mat and F_DEADLY) <> 0) then
      for A := 0 to gAntCount - 1 do
        if (gAntState[A] = AS_ALIVE) and (gAntIdx[A] = Idx) then KillAnt(A);
  end
  else if OldM = M_EXIT then
  begin
    gExitIdx := -1;
    gState := ST_LOST;
    DrawHud;
  end
  else if (IsWater(Mat) and IsLava(OldM)) or
          (IsLava(Mat) and IsWater(OldM)) then
    Mat := M_BOULDER
  else if ((Mat = M_GAS) and IsLava(OldM)) or
          (IsLava(Mat) and (OldM = M_GAS)) then
    Mat := M_BLAST3
  else if ((Mat = M_SUGAR) and IsLava(OldM)) or
          (IsLava(Mat) and (OldM = M_SUGAR)) then
    Mat := M_BLAST1;

  gMap[Idx] := Byte(Mat);
  DrawCell(Idx);
end;

procedure MoveTo(I1, I2, Mat: Integer);
begin
  gMap[I1] := M_EMPTY;
  DrawCell(I1);
  SetCell(I2, Mat);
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
    if (M <> M_STEEL) and (M < ChildMat) then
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
  Below := gMap[DownI];

  if (Below = M_EMPTY) or (Below = M_ANT) or
     ((M = M_SUGAR) and IsLava(Below)) then
  begin
    MoveTo(Idx, DownI, M);
    StepBoulderOrSugar := 2;
    Exit;
  end;

  if IsWater(Below) or (Below = M_GAS) then
  begin
    SetCell(Idx, Below);
    SetCell(DownI, M);
    StepBoulderOrSugar := 2;
    Exit;
  end;

  if (Below = M_BOULDER) or (Below = M_SUGAR) then
  begin
    D := DirPref;
    for K := 0 to 1 do
    begin
      SideI := Idx + D;
      if (gMap[SideI] = M_EMPTY) and (gMap[SideI + 32] = M_EMPTY) then
      begin
        MoveTo(Idx, SideI, M);
        StepBoulderOrSugar := 1;
        Exit;
      end;
      D := -D;
    end;
  end;
end;

function CanFluidEnter(M, NM: Integer): Boolean;
begin
  if NM = M_EMPTY then
    CanFluidEnter := True
  else if IsLava(M) then
    CanFluidEnter := IsWater(NM) or (NM = M_GAS) or (NM = M_SUGAR) or (NM = M_ANT)
  else
    CanFluidEnter := IsLava(NM);
end;

function FlowInto(Idx, NIdx, M: Integer): Boolean;
var
  NM, FullM, HalfM: Integer;
begin
  NM := gMap[NIdx];
  if CanFluidEnter(M, NM) then
  begin
    MoveTo(Idx, NIdx, M);
    FlowInto := True;
    Exit;
  end;
  FullM := M and $FE;
  HalfM := FullM or 1;
  if (M <> M_GAS) and (NM = HalfM) then
  begin
    if M = HalfM then
      MoveTo(Idx, NIdx, FullM)
    else
    begin
      SetCell(Idx, HalfM);
      SetCell(NIdx, FullM);
    end;
    FlowInto := True;
  end
  else
    FlowInto := False;
end;

// Returns 0=none, 1=same row, 2=down row (+32), 3=up row (-32)
function StepFluid(Idx, M, Dy, DirPref: Integer): Integer;
var
  K, D, NIdx, NM, VRet, HalfM: Integer;
begin
  StepFluid := 0;
  if IsLava(M) and ((gSweep and 1) <> 0) then Exit;
  if Dy > 0 then VRet := 2 else VRet := 3;

  // 1. Vertical flow (+32 water/lava, -32 gas)
  NIdx := Idx + Dy;
  if FlowInto(Idx, NIdx, M) then
  begin
    StepFluid := VRet;
    Exit;
  end;
  NM := gMap[NIdx];
  if (M = M_GAS) and IsWater(NM) then
  begin
    SetCell(Idx, NM);
    SetCell(NIdx, M_GAS);
    StepFluid := VRet;
    Exit;
  end;

  // Don't splash/split sideways when sitting on a falling stream of the same fluid
  if NM = M then
    if gMap[NIdx + Dy] = M_EMPTY then Exit;

  // 2. Diagonal flow (gas, water, and half-liquids over ledges)
  if M <> M_LAVA then
  begin
    D := DirPref;
    for K := 0 to 1 do
    begin
      if gMap[Idx + D] = M_EMPTY then
        if FlowInto(Idx, Idx + Dy + D, M) then
        begin
          StepFluid := VRet;
          Exit;
        end;
      D := -D;
    end;
  end;

  // 3. Sideways spread (full splits into 2 halves; water sloshes with half; halves settle)
  HalfM := M or 1;
  D := DirPref;
  for K := 0 to 1 do
  begin
    NIdx := Idx + D;
    NM := gMap[NIdx];
    if M = M_GAS then
    begin
      if CanFluidEnter(M, NM) then
      begin
        MoveTo(Idx, NIdx, M);
        StepFluid := 1;
        Exit;
      end;
    end
    else if M = HalfM then
    begin
      if (NM <> M_EMPTY) and CanFluidEnter(M, NM) then
      begin
        MoveTo(Idx, NIdx, M);
        StepFluid := 1;
        Exit;
      end;
    end
    else if NM = M_EMPTY then
    begin
      SetCell(Idx, HalfM);
      SetCell(NIdx, HalfM);
      StepFluid := 1;
      Exit;
    end
    else if (M = M_WATER) and (NM = M_WATER_HALF) then
    begin
      SetCell(Idx, M_WATER_HALF);
      SetCell(NIdx, M_WATER);
      StepFluid := 1;
      Exit;
    end
    else if CanFluidEnter(M, NM) then
    begin
      MoveTo(Idx, NIdx, M);
      StepFluid := 1;
      Exit;
    end;
    D := -D;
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
      else if M <= M_LAVA_HALF then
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
          Act := StepFluid(Idx, M, -32, DirPref)
        else if M <= M_SUGAR then
          Act := StepBoulderOrSugar(Idx, M, DirPref)
        else if M <= M_LAVA_HALF then
          Act := StepFluid(Idx, M, 32, DirPref)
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
  A, OldIdx, NIdx, PushI, Target: Integer;
begin
  if gState <> ST_PLAYING then Exit;
  A := gActiveAnt;
  if gAntState[A] <> AS_ALIVE then Exit;

  OldIdx := gAntIdx[A];
  NIdx := OldIdx + Delta;
  Target := gMap[NIdx];

  if (Target = M_EXIT) and gExitOpen then
  begin
    gMap[OldIdx] := M_EMPTY;
    DrawCell(OldIdx);
    SaveAnt(A);
    Exit;
  end;
  if (Target and F_SOLID) <> 0 then Exit;

  if Target = M_BOULDER then
  begin
    if (Delta <> -1) and (Delta <> 1) then Exit;
    PushI := NIdx + Delta;
    if gMap[PushI] <> M_EMPTY then Exit;
    gMap[PushI] := M_BOULDER;
    gMap[NIdx] := M_EMPTY;
    DrawCell(PushI);
    Target := M_EMPTY;
  end;

  if (Target = M_GAS) or IsWater(Target) then
    gMap[OldIdx] := Byte(Target)
  else
    gMap[OldIdx] := M_EMPTY;

  if (Target and F_DEADLY) <> 0 then
  begin
    DrawCell(OldIdx);
    KillAnt(A);
    Exit;
  end;

  gMap[NIdx] := M_ANT;
  gAntIdx[A] := NIdx;
  DrawCell(OldIdx);
  DrawCell(NIdx);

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
      Continue;
    end;

    if gState = ST_LOST then
    begin
      if (gAct = ACT_RETRY) or (gAct = ACT_SWITCH) then
        LoadLevel(gCurLevel)
      else if gAct = ACT_NEXT then
        LoadLevel((gCurLevel + 1) mod NUM_LEVELS)
      else if gAct = ACT_PREV then
        LoadLevel((gCurLevel + NUM_LEVELS - 1) mod NUM_LEVELS);
      Continue;
    end;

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
