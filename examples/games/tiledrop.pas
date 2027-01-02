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

{$B-}
{$I graph.pas}
{$I tiles.pas}
{$I joystick.pas}

const
  MAPY       = 20;
  MAPX       = 11;
  MAX_BLOCKS = 6;     // 0 to 6
  TILE_EMPTY   = 0;
  TILE_WALL    = 1;
  TILE_FLASH   = 9;
  TILE_WALL_B  = 10;
  TILE_WALL_BL = 11;
  TILE_WALL_BR = 12;

  EDGE_L   = 1;
  EDGE_R   = 2;
  EDGE_T   = 4;
  EDGE_B   = 8;
  EDGE_ALL = 15;

  COL_BG       = 0;
  COL_HI       = 1;
  COL_SHAD     = 2;
  COL_TEXT     = 3;
  COL_WHITE    = 7;
  COL_GOLD_HI  = 10;
  COL_GOLD_MID = 11;
  COL_GOLD_LO  = 12;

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

  // 13-entry RGB palette: slots 0..2 are background + shared bevel greys (C64 $D021..$D023);
  // slots 3..9 map to 7 distinct piece colors; slots 10..12 form the metallic gold font ramp.
  gTilePal : array[0..38] of byte = (
      0,   0,   0,  // 0: background (black)
    180, 180, 180,  // 1: highlight / brick (light grey)
     72,  72,  72,  // 2: shadow / mortar (dark grey)
    248, 240,  88,  // 3: yellow (T-piece & gold mid-high)
     80, 224, 224,  // 4: cyan (O-piece)
    192,  32,  32,  // 5: red (J-piece)
     64, 200,  64,  // 6: green (I-piece)
    255, 255, 255,  // 7: white (L-piece & line flash)
    196,  68, 208,  // 8: purple (S-piece)
     56,  68, 200,  // 9: blue (Z-piece)
    255, 248, 176,  // 10: pale bright gold (font specular highlight)
    240, 176,  32,  // 11: rich gold (font top/lower-mid)
    208, 104,  16   // 12: deep amber-orange (font bottom shade)
  );

var
  // Display & timing state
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
procedure SetOrigin(cols, rows : Integer);
begin
  gOriginX := (TileCols - cols) div 2;
  gOriginY := (TileRows - rows) div 2;
  if gOriginX < 0 then gOriginX := 0;
  if gOriginY < 0 then gOriginY := 0;
end;

procedure DefineBevel(tileId, bodyCol, hiCol, shadCol, edges : Integer);
var
  buf       : array[0..63] of byte;
  x, y, idx : Integer;
  c         : byte;
begin
  idx := 0;
  for y := 0 to 7 do
    for x := 0 to 7 do
    begin
      if (((edges and EDGE_R) <> 0) and (x = 7)) or
         (((edges and EDGE_B) <> 0) and (y = 7)) then
        c := COL_BG
      else if (((edges and EDGE_R) <> 0) and (x = 6)) or
              (((edges and EDGE_B) <> 0) and (y = 6)) then
        c := shadCol
      else if (((edges and EDGE_L) <> 0) and (x = 0)) or
              (((edges and EDGE_T) <> 0) and (y = 0)) then
        c := hiCol
      else if (edges = (EDGE_R or EDGE_B)) and (x = 0) and (y = 0) then
        c := hiCol
      else if (edges = (EDGE_L or EDGE_B)) and (y = 0) and (x = 7) then
        c := hiCol
      else if (edges = (EDGE_L or EDGE_B)) and (y = 0) and (x = 6) then
        c := shadCol
      else
        c := bodyCol;
      buf[idx] := c;
      Inc(idx);
    end;
  DefineTile(tileId, buf, 0);
end;

procedure InitFont;
const
  kGoldRamp : array[0..7] of byte = (
    COL_GOLD_MID, COL_GOLD_HI, COL_TEXT, COL_TEXT,
    COL_GOLD_MID, COL_GOLD_LO, COL_GOLD_LO, COL_GOLD_LO
  );
var
  bits     : array[0..7] of byte;
  buf      : array[0..63] of byte;
  ch, x, y : Integer;
  row, idx : Integer;
  col      : byte;
begin
  // Shade ASCII 32..90 (' '..'Z') from system glyphs with a metallic gold vertical gradient;
  // TileFlagHiRes preserves crisp 8x8 hires yellow on C64 while keeping full shading on 4/8/24-bpp.
  for ch := 32 to 90 do
  begin
    if GetGlyph(Chr(ch), bits) then
    begin
      idx := 0;
      for y := 0 to 7 do
      begin
        row := bits[y];
        col := kGoldRamp[y];
        for x := 0 to 7 do
        begin
          if (row and $80) <> 0 then
            buf[idx] := col
          else
            buf[idx] := COL_BG;
          row := row shl 1;
          Inc(idx);
        end;
      end;
      DefineTile(ch, buf, TileFlagHiRes);
      DefineTileGlyph(ch, Chr(ch), ' ', COL_TEXT, COL_BG);
    end;
  end;
end;

procedure InitTileset;
var
  id : Integer;
begin
  // Tile 0 (TILE_EMPTY) is cleared to blank pal[0] by InitTiles.
  // Continuous beveled silver playfield rail (vertical walls, bottom bar, BL/BR corners)
  DefineBevel(TILE_WALL,    COL_HI, COL_WHITE, COL_SHAD, EDGE_L or EDGE_R);
  DefineTileGlyph(TILE_WALL,    '|', '|', COL_HI, COL_BG);
  DefineBevel(TILE_WALL_B,  COL_HI, COL_WHITE, COL_SHAD, EDGE_T or EDGE_B);
  DefineTileGlyph(TILE_WALL_B,  '=', '=', COL_HI, COL_BG);
  DefineBevel(TILE_WALL_BL, COL_HI, COL_WHITE, COL_SHAD, EDGE_L or EDGE_B);
  DefineTileGlyph(TILE_WALL_BL, '+', '+', COL_HI, COL_BG);
  DefineBevel(TILE_WALL_BR, COL_HI, COL_WHITE, COL_SHAD, EDGE_R or EDGE_B);
  DefineTileGlyph(TILE_WALL_BR, '+', '+', COL_HI, COL_BG);

  // Tiles 2..8: 7 beveled tetromino blocks
  for id := 2 to 8 do
  begin
    DefineBevel(id, id + 1, COL_HI, COL_SHAD, EDGE_ALL);
    case id of
      3, 5: DefineTileGlyph(id, '[', ']', COL_BG, id + 1);
      4, 6: DefineTileGlyph(id, '(', ')', COL_BG, id + 1);
      else  DefineTileGlyph(id, '{', '}', COL_BG, id + 1);
    end;
  end;

  // Tile 9: bright white completed-line flash
  DefineBevel(TILE_FLASH, COL_WHITE, COL_WHITE, COL_WHITE, EDGE_ALL);
  DefineTileGlyph(TILE_FLASH, '*', '*', COL_BG, COL_WHITE);

  InitFont;
end;

procedure InitDisplay;
begin
  InitTiles;
  gFps := GetRefreshRate;
  gHasVSync := gFps > 0;
  if not gHasVSync then
    gFps := 50;
  gPrevJoy := 0;

  SetTilePalette(gTilePal, 13);
  SetTileBorder(COL_BG);
  InitTileset;
end;

procedure WaitVBlank;
begin
  if gHasVSync then
    WaitVSync
  else
    Delay(20);
end;

procedure PutTile(x, y, tile : byte);
begin
  DrawTile(gOriginX + x, gOriginY + y, tile);
end;

procedure Print(x, y : byte; const txt : string);
begin
  if Length(txt) > 0 then
    WriteTiles(gOriginX + x, gOriginY + y, txt[1], Length(txt));
end;

procedure PrintNum(x, y, width : byte; n : Integer);
var
  s   : string[6];
  pad : Integer;
  i   : Integer;
begin
  Str(n, s);
  pad := Integer(width) - Length(s);
  if pad < 0 then pad := 0;
  for i := 0 to pad - 1 do
    PutTile(x + i, y, TILE_EMPTY);
  if Length(s) > 0 then
    WriteTiles(gOriginX + x + pad, gOriginY + y, s[1], Length(s));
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
            DoneTiles;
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
  ClearTiles(TILE_EMPTY);
  SetOrigin(26, 19);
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
    PutTile(0, y, TILE_WALL);
    PutTile(MAPX, y, TILE_WALL);
  end;

  for x := 0 to MAPX do
    gMap[MAPY, x] := TILE_WALL;
  PutTile(0, MAPY, TILE_WALL_BL);
  PutTile(MAPX, MAPY, TILE_WALL_BR);
  for x := 1 to MAPX - 1 do
    PutTile(x, MAPY, TILE_WALL_B);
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
        if Clear then tile := TILE_EMPTY;
        PutTile(X + c, Y + r, tile);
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
            PutTile(x, dst, v);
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
        PutTile(x, dst, TILE_EMPTY);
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
          PutTile(x, y, TILE_FLASH);
    Delay(200);

    for y := 0 to MAPY - 1 do
      if complete[y] then
        for x := 1 to MAPX - 1 do
          PutTile(x, y, TILE_EMPTY);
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

  ClearTiles(TILE_EMPTY);
  SetOrigin(19, 21);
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

  Print(1, 10, 'GAME  OVER');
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
