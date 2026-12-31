(* PASTA/80 Graph extensions *)
{$l graph_p.ir4}

const
  EmptyFill = 0;
  SolidFill = 1;

function GetMaxX: Integer; external 'pas_getmaxx';
function GetMaxY: Integer; external 'pas_getmaxy';
function GetMaxColor: Integer; external 'pas_getmaxcolor';
function GetPaletteDepth: Integer; external 'gfxpaldepth';
function GetColor: Integer; external 'pas_getcolor';
procedure MoveTo(X, Y: Integer); external 'pas_moveto';
procedure LineTo(X, Y: Integer); external 'pas_lineto';
procedure LineRel(DX, DY: Integer); external 'pas_draw';
procedure Line(X1, Y1, X2, Y2: Integer); external 'pas_line';
procedure Rectangle(X1, Y1, X2, Y2: Integer); external 'pas_rectangle';
procedure Bar(X1, Y1, X2, Y2: Integer); external 'pas_bar';
procedure SetFillStyle(Pattern, Color: Integer); external 'pas_setfillstyle';
procedure PutPixel(X, Y, Color: Integer); external 'pas_putpixel';
function GetPixel(X, Y: Integer): Integer; external 'pas_getpixel';
procedure OpenGraph(Width, Height, Colors: Integer); external 'pas_opengraph';
procedure CloseGraph; external 'pas_closegraph';
procedure OutTextXY(X, Y: Integer; TextString: String); external 'pas_outtextxy';
function TextWidth(TextString: String): Integer; external 'pas_textwidth';
function TextHeight(TextString: String): Integer; external 'pas_textheight';
function GetGlyph(Ch: Char; var Buf): Boolean; external 'gfxglyph';
function RGBToColor(R, G, B: Integer): Integer; external 'pas_rgbtocolor';
procedure GetRGBPalette(ColorNum: Integer; var RedValue, GreenValue, BlueValue: Integer); external 'pas_getrgbpalette';
procedure SetRGBPalette(ColorNum, RedValue, GreenValue, BlueValue: Integer); external 'pas_setrgbpalette';

{$ifndef __VSYNC_DECLARED}
{$define __VSYNC_DECLARED}
function GetRefreshRate: Integer; external 'gfxhz';
procedure WaitVSync; external 'gfxvsync';
{$endif}
