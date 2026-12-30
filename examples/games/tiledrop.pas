// ****************************************************************************************************************
//
//  TileDrop - A simple falling-block game
//
//  Original PASTA/80 Pascal Version Copyright (c) 2026 Mike Dailly
//  Adapted and optimized for PASTA/84 (IR4th)
//
//  MIT License
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in all
//  copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
//  OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
//  SOFTWARE.
//
// ****************************************************************************************************************
program TileDrop;

{$I graph.pas}
{$I joystick.pas}

const
  MAPY       = 20;
  MAPX       = 11;
  MAX_BLOCKS = 6;     // 0 to 6
  TILE_WALL  = 1;
  TILE_FLASH = 6;

type
  eAction      = (ActNone, ActLeft, ActRight, ActDown, ActUp, ActFire, ActStart);
  tBlockArray  = array[0..15] of byte;
  tLineFlags   = array[0..MAPY] of Boolean;

const
  gBlocks : array[0..111] of byte = (
    0,0,0,0, 0,3,3,0, 0,3,3,0, 0,0,0,0,
    0,2,0,0, 0,2,2,0, 0,2,0,0, 0,0,0,0,
    0,0,4,0, 0,0,4,0, 0,4,4,0, 0,0,0,0,
    0,5,0,0, 0,5,0,0, 0,5,0,0, 0,5,0,0,
    0,6,0,0, 0,6,0,0, 0,6,6,0, 0,0,0,0,
    0,0,0,0, 0,7,7,0, 7,7,0,0, 0,0,0,0,
    0,0,0,0, 8,8,0,0, 0,8,8,0, 0,0,0,0
  );

var
  // Display & timing state
  gTileColors : array[0..8] of Integer;
  gTextColor  : Integer;
  gCharW      : Integer;
  gTileW      : Integer;
  gTileH      : Integer;
  gTextStepX  : Integer;
  gScreenW    : Integer;
  gScreenH    : Integer;
  gOriginX    : Integer;
  gOriginY    : Integer;
  gFps        : Integer;
  gHasVSync   : Boolean;
  gPrevJoy    : Integer;

  // Game state
  gStartLevel    : byte;
  gMap           : array[0..MAPY, 0..MAPX] of byte;
  gBlock         : tBlockArray;
  gHasBlock      : Boolean;
  gStartDelay    : Integer;
  gBlockX        : byte;
  gBlockY        : byte;
  gDropTimer     : byte;
  gDropInterval  : byte;
  gScore         : Integer;
  gLines         : Integer;
  gLevel         : byte;


// *********************************************************************************************************
// Display, timing, and input helpers
// *********************************************************************************************************
procedure SetOrigin(pixelW, rows, stepX : Integer);
begin
  gTextStepX := stepX;
  gOriginX := ((gScreenW - pixelW) div (2 * gCharW)) * gCharW;
  gOriginY := ((gScreenH - rows * gTileH) div (2 * gTileH)) * gTileH;
  if gOriginX < 0 then gOriginX := 0;
  if gOriginY < 0 then gOriginY := 0;
end;

procedure InitDisplay;
begin
  OpenGraph(256, 192, 256);
  gScreenW := GetMaxX + 1;
  gScreenH := GetMaxY + 1;
  gCharW := TextWidth('A');
  gTileH := TextHeight('A');
  if gCharW < 1 then gCharW := 1;
  if gTileH < 1 then gTileH := 1;
  gTileW := gCharW;
  if (gTileW = 1) and (gTileH <= 2) then
    gTileW := 2;

  gFps := GetRefreshRate;
  gHasVSync := gFps > 0;
  if not gHasVSync then
    gFps := 50;
  gPrevJoy := 0;

  // Colors derived from original tiles.pal (plus distinct wall and Z-piece colors)
  gTileColors[0] := RGBToColor(0, 0, 0);
  gTileColors[1] := RGBToColor(160, 160, 180);
  gTileColors[2] := RGBToColor(255, 255, 0);
  gTileColors[3] := RGBToColor(109, 255, 255);
  gTileColors[4] := RGBToColor(255, 36, 36);
  gTileColors[5] := RGBToColor(0, 255, 0);
  gTileColors[6] := RGBToColor(255, 145, 109);
  gTileColors[7] := RGBToColor(255, 182, 182);
  gTileColors[8] := RGBToColor(145, 109, 182);
  gTextColor := RGBToColor(255, 218, 0);
  Border(gTileColors[0]);
end;

procedure CLS;
begin
  TextBackground(gTileColors[0]);
  ClrScr;
end;

procedure WaitVBlank;
begin
  if gHasVSync then
    WaitVSync
  else
    Delay(20);
end;

procedure DrawTile(x, y, tile : byte);
var
  px, py : Integer;
begin
  px := gOriginX + Integer(x) * gTileW;
  py := gOriginY + Integer(y) * gTileH;
  if (px < 0) or (py < 0) or (px + gTileW > gScreenW) or (py + gTileH > gScreenH) then
    Exit;
  SetFillStyle(SolidFill, gTileColors[tile]);
  Bar(px, py, px + gTileW - 1, py + gTileH - 1);
end;

procedure Print(x, y : byte; const txt : string);
begin
  SetColor(gTextColor);
  OutTextXY(gOriginX + Integer(x) * gTextStepX, gOriginY + Integer(y) * gTileH, txt);
end;

procedure DrawTextBox(px, py, cols : Integer; const txt : string; rightAlign : Boolean);
var
  pad : Integer;
begin
  SetFillStyle(SolidFill, gTileColors[0]);
  Bar(px, py, px + cols * gCharW - 1, py + gTileH - 1);
  if rightAlign then
  begin
    pad := cols - Length(txt);
    if pad < 0 then pad := 0;
  end
  else
    pad := 0;
  SetColor(gTextColor);
  OutTextXY(px + pad * gCharW, py, txt);
end;

procedure PrintNum(x, y, width : byte; n : Integer);
var
  s : string;
begin
  Str(n, s);
  DrawTextBox(gOriginX + Integer(x) * gTextStepX, gOriginY + Integer(y) * gTileH, width, s, True);
end;

function ReadInput : eAction;
var
  ch       : Char;
  ext      : Byte;
  joy, trg : Integer;
begin
  ReadInput := ActNone;

  if JoyCount > 0 then
  begin
    joy := JoyState(0);
    trg := joy and not gPrevJoy;
    gPrevJoy := joy;
    if (trg and JoyLeft) <> 0 then begin ReadInput := ActLeft; Exit; end;
    if (trg and JoyRight) <> 0 then begin ReadInput := ActRight; Exit; end;
    if (trg and JoyDown) <> 0 then begin ReadInput := ActDown; Exit; end;
    if (trg and JoyUp) <> 0 then begin ReadInput := ActUp; Exit; end;
    if (trg and JoyFire) <> 0 then begin ReadInput := ActFire; Exit; end;
    if (trg and JoyStart) <> 0 then begin ReadInput := ActStart; Exit; end;
  end;

  if KeyPressed then
  begin
    ch := ReadKey;
    if ch = #0 then
    begin
      if KeyPressed then
        ext := Ord(ReadKey)
      else
        ext := 0;
      case ext of
        $4B: ReadInput := ActLeft;
        $4D: ReadInput := ActRight;
        $50: ReadInput := ActDown;
        $48: ReadInput := ActUp;
      end;
    end
    else
    begin
      ch := UpCase(ch);
      case ch of
        #27, 'Q':
          begin
            CloseGraph;
            Halt;
          end;
        '1', #13:      ReadInput := ActStart;
        '2', 'W':      ReadInput := ActUp;
        '3', 'A', '6': ReadInput := ActDown;
        'Z', 'O', '5': ReadInput := ActLeft;
        'X', 'P', '8': ReadInput := ActRight;
        ' ':           ReadInput := ActFire;
      end;
    end;
  end;
end;


// *********************************************************************************************************
// Front End
// *********************************************************************************************************
procedure DrawStartLevel;
begin
  PrintNum(12, 13, 2, gStartLevel);
end;

procedure RunMenu;
var
  act : eAction;
begin
  CLS;
  SetOrigin(26 * gCharW, 19, gCharW);
  Print(0, 0, '1  -  START GAME');
  Print(0, 2, '2  -  INCREASE START LEVEL');
  Print(0, 4, '3  -  DECREASE START LEVEL');
  Print(7, 11, 'START LEVEL');
  DrawStartLevel;
  Print(1, 18, 'TILEDROP BY MIKE DAILLY');

  while True do
  begin
    WaitVBlank;
    act := ReadInput;
    if (act = ActStart) or (act = ActFire) then
      Exit
    else if act = ActUp then
    begin
      if gStartLevel < 20 then
      begin
        Inc(gStartLevel);
        DrawStartLevel;
      end;
    end
    else if act = ActDown then
    begin
      if gStartLevel > 0 then
      begin
        Dec(gStartLevel);
        DrawStartLevel;
      end;
    end;
  end;
end;


// *********************************************************************************************************
// Game Processing
// *********************************************************************************************************
procedure UpdateDropSpeed;
var
  spd, minSpd : Integer;
begin
  spd := (gFps * 3) div 5 - (Integer(gLevel) * gFps) div 25;
  minSpd := (gFps + 12) div 15;
  if spd < minSpd then spd := minSpd;
  gDropInterval := spd;
end;

procedure PrintPanel;
begin
  PrintNum(14, 3, 5, gScore);
  PrintNum(14, 9, 5, gLevel);
  PrintNum(14, 14, 5, gLines);
end;

procedure PickBlock;
var
  sel, index, b : Byte;
begin
  sel := Random(MAX_BLOCKS + 1);
  index := sel * 16;
  for b := 0 to 15 do
    gBlock[b] := gBlocks[index + b];
  gBlockX := 4;
  gBlockY := 0;
  gHasBlock := True;
end;

procedure DrawPlayArea;
var
  x, y : byte;
begin
  FillChar(gMap, SizeOf(gMap), 0);

  for y := 0 to MAPY - 1 do
  begin
    gMap[y, 0] := TILE_WALL;
    gMap[y, MAPX] := TILE_WALL;
    DrawTile(0, y, TILE_WALL);
    DrawTile(MAPX, y, TILE_WALL);
  end;

  for x := 0 to MAPX do
  begin
    gMap[MAPY, x] := TILE_WALL;
    DrawTile(x, MAPY, TILE_WALL);
  end;
end;

function IsEmpty(X, Y : Byte; var Block : tBlockArray) : Boolean;
var
  r, c, idx, cx : Byte;
begin
  idx := 0;
  for r := 0 to 3 do
  begin
    for c := 0 to 3 do
    begin
      if Block[idx] > 0 then
      begin
        cx := X + c;
        if cx < 240 then
          if gMap[Y + r, cx] <> 0 then
          begin
            IsEmpty := False;
            Exit;
          end;
      end;
      Inc(idx);
    end;
  end;
  IsEmpty := True;
end;

procedure DrawInToMap(X, Y : Byte);
var
  r, c, idx : Byte;
begin
  idx := 0;
  for r := 0 to 3 do
  begin
    for c := 0 to 3 do
    begin
      if gBlock[idx] > 0 then
        gMap[Y + r, X + c] := gBlock[idx];
      Inc(idx);
    end;
  end;
end;

procedure DrawBlock(X, Y : Byte; Clear : Boolean);
var
  r, c, idx, tile : Byte;
begin
  idx := 0;
  for r := 0 to 3 do
  begin
    for c := 0 to 3 do
    begin
      tile := gBlock[idx];
      if tile > 0 then
      begin
        if Clear then tile := 0;
        DrawTile(X + c, Y + r, tile);
      end;
      Inc(idx);
    end;
  end;
end;

procedure RotateBlock;
var
  rot     : tBlockArray;
  r, c, i : byte;
begin
  for r := 0 to 3 do
    for c := 0 to 3 do
      rot[r * 4 + c] := gBlock[(3 - c) * 4 + r];

  if IsEmpty(gBlockX, gBlockY, rot) then
    for i := 0 to 15 do
      gBlock[i] := rot[i];
end;

procedure CompressMap(var complete : tLineFlags);
var
  x, dst, src : Integer;
  v           : byte;
begin
  dst := MAPY - 1;
  for src := MAPY - 1 downto 0 do
  begin
    if not complete[src] then
    begin
      if dst <> src then
        for x := 1 to MAPX - 1 do
        begin
          v := gMap[src, x];
          if gMap[dst, x] <> v then
          begin
            gMap[dst, x] := v;
            DrawTile(x, dst, v);
          end;
        end;
      Dec(dst);
    end;
  end;

  while dst >= 0 do
  begin
    for x := 1 to MAPX - 1 do
      if gMap[dst, x] <> 0 then
      begin
        gMap[dst, x] := 0;
        DrawTile(x, dst, 0);
      end;
    Dec(dst);
  end;
end;

procedure DetectFullLines;
var
  complete       : tLineFlags;
  i, x, y, count : byte;
  newLevel       : Integer;
begin
  count := MAPY;
  for y := 0 to MAPY - 1 do
  begin
    complete[y] := True;
    for x := 1 to MAPX - 1 do
    begin
      if gMap[y, x] = 0 then
      begin
        complete[y] := False;
        Dec(count);
        Break;
      end;
    end;
  end;

  if count = 0 then Exit;
  Inc(gLines, count);

  case count of
    1: Inc(gScore, 40);
    2: Inc(gScore, 100);
    3: Inc(gScore, 300);
    4: Inc(gScore, 1200);
  end;

  newLevel := Integer(gStartLevel) + (gLines div 10);
  if newLevel > 20 then newLevel := 20;
  if newLevel > gLevel then
  begin
    gLevel := newLevel;
    UpdateDropSpeed;
  end;

  // Flash completed lines 5 times
  for i := 0 to 4 do
  begin
    for y := 0 to MAPY - 1 do
      if complete[y] then
        for x := 1 to MAPX - 1 do
          DrawTile(x, y, TILE_FLASH);
    Delay(200);

    for y := 0 to MAPY - 1 do
      if complete[y] then
        for x := 1 to MAPX - 1 do
          DrawTile(x, y, 0);
    Delay(200);
  end;

  for y := 0 to MAPY - 1 do
    if complete[y] then
      for x := 1 to MAPX - 1 do
        gMap[y, x] := 0;

  CompressMap(complete);
  PrintPanel;
end;

procedure RunGame;
var
  act       : eAction;
  spawnWait : Integer;
  hit       : Boolean;
begin
  spawnWait := (gFps * 3) div 5;
  gHasBlock := False;
  gStartDelay := spawnWait;
  gScore := 0;
  gLines := 0;
  gLevel := gStartLevel;
  UpdateDropSpeed;

  CLS;
  SetOrigin(14 * gTileW + 5 * gCharW, 21, gTileW);
  DrawPlayArea;
  Print(14, 2, 'SCORE');
  Print(14, 8, 'LEVEL');
  Print(14, 13, 'LINES');
  PrintPanel;

  while True do
  begin
    WaitVBlank;
    act := ReadInput;

    if gStartDelay > 0 then
      Dec(gStartDelay)
    else if not gHasBlock then
    begin
      PickBlock;
      hit := IsEmpty(gBlockX, gBlockY, gBlock);
      gDropTimer := gDropInterval;
      DrawBlock(gBlockX, gBlockY, False);
      if not hit then
        Break;
    end
    else
    begin
      if gDropTimer > 0 then
        Dec(gDropTimer)
      else
      begin
        gDropTimer := gDropInterval;
        if IsEmpty(gBlockX, gBlockY + 1, gBlock) then
        begin
          DrawBlock(gBlockX, gBlockY, True);
          Inc(gBlockY);
          DrawBlock(gBlockX, gBlockY, False);
        end
        else
        begin
          DrawInToMap(gBlockX, gBlockY);
          gStartDelay := spawnWait;
          gHasBlock := False;
          DetectFullLines;
        end;
      end;

      if gHasBlock then
      begin
        case act of
          ActLeft:
            if IsEmpty(gBlockX - 1, gBlockY, gBlock) then
            begin
              DrawBlock(gBlockX, gBlockY, True);
              Dec(gBlockX);
              DrawBlock(gBlockX, gBlockY, False);
            end;
          ActRight:
            if IsEmpty(gBlockX + 1, gBlockY, gBlock) then
            begin
              DrawBlock(gBlockX, gBlockY, True);
              Inc(gBlockX);
              DrawBlock(gBlockX, gBlockY, False);
            end;
          ActDown:
            gDropTimer := 0;
          ActUp, ActFire:
            begin
              DrawBlock(gBlockX, gBlockY, True);
              RotateBlock;
              DrawBlock(gBlockX, gBlockY, False);
            end;
        end;
      end;
    end;
  end;

  DrawTextBox(gOriginX + gTileW + (10 * gTileW - 10 * gCharW) div 2,
              gOriginY + 10 * gTileH, 10, 'GAME  OVER', False);
  Delay(3000);
end;


// *********************************************************************************************************
// Main Start up
// *********************************************************************************************************
begin
  InitDisplay;
  Randomize;
  while True do
  begin
    RunMenu;
    RunGame;
  end;
end.
