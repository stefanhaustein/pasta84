(* PASTA/80 Tilemap declarations *)
{$l tile.ir4}

const
  TileFlagHiRes = 1;

procedure InitTiles; external 'tileinit';
procedure DoneTiles; external 'tiledone';
function TileCols: Integer; external 'tilecols';
function TileRows: Integer; external 'tilerows';
function TileCount: Integer; external 'tilecount';
procedure SetTilePalette(const Pal; NColors: Integer); external 'tilepal';
procedure SetTileBorder(ColorIdx: Integer); external 'tileborder';
function DefineTile(Id: Integer; const Data; Flags: Integer): Boolean; external 'tiledef';
function DefineTile1(Id: Integer; const Bits; Fg: Integer): Boolean; external 'tiledef1';
procedure DefineTileGlyph(Id: Integer; C0, C1: Char; Fg, Bg: Integer); external 'tileglyph';
procedure DrawTile(Col, Row, Id: Integer); external 'tiledraw';
procedure WriteTiles(Col, Row: Integer; const Data; Len: Integer); external 'tilewrite';
procedure ClearTiles(Id: Integer); external 'tileclear';
procedure LoadTileFont(Dst, First, Count, Fg: Integer); external 'tilefont';

{$ifndef __VSYNC_DECLARED}
{$define __VSYNC_DECLARED}
function GetRefreshRate: Integer; external 'gfxhz';
procedure WaitVSync; external 'gfxvsync';
{$endif}
