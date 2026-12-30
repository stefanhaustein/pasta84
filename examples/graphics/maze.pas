program Maze;

{$a-,k-}
{$i sysutils.pas}
{$i graph.pas}

const
  DX: array[0..3] of Integer = (5, -5, 0, 0);
  DY: array[0..3] of Integer = (0, 0, 5, -5);

var
  SX, SY, SSeen: array[0..1699] of Byte;
  FgCol: Integer;

procedure Carve(StartX, StartY: Integer);
var
  SP, X, Y, NX, NY, D, Bit: Integer;
begin
  SP := 0;
  SX[0] := StartX;
  SY[0] := StartY;
  SSeen[0] := 0;
  PutPixel(StartX, StartY, FgCol);
  while SP >= 0 do
  begin
    if SSeen[SP] = 15 then
      Dec(SP)
    else
    begin
      D := Random(4);
      Bit := 1 shl D;
      if (SSeen[SP] and Bit) = 0 then
      begin
        SSeen[SP] := SSeen[SP] or Bit;
        X := SX[SP];
        Y := SY[SP];
        NX := X + DX[D];
        NY := Y + DY[D];
        if not Point(NX, NY) then
        begin
          Line(X, Y, NX, NY);
          Inc(SP);
          SX[SP] := NX;
          SY[SP] := NY;
          SSeen[SP] := 0;
        end;
      end;
    end;
  end;
end;

var
  TDraw, TFill: Real;
  MazeW, MazeH: Integer;

begin
  Randomize;
  OpenGraph(256, 176, 2);
  FgCol := RGBToColor(255, 255, 255);
  SetColor(FgCol);
  MazeW := GetMaxX;
  if MazeW > 255 then MazeW := 255;
  MazeW := (MazeW div 5) * 5;
  MazeH := GetMaxY;
  if MazeH > 175 then MazeH := 175;
  MazeH := ((MazeH - 10) div 5) * 5;

  TDraw := 0.0;
  TFill := 0.0;

  repeat
    ClrScr;
    (* On the Agon, the VDP fills asynchronously, so there's nothing to measure. *)
    Write('Draw: ', TDraw:5:0, ' ms    Fill: ', TFill:5:0, ' ms');

    TDraw := GetTickCount;

    MoveTo(0, 10);
    LineRel(MazeW, 0);
    LineRel(0, MazeH);
    LineRel(-MazeW, 0);
    LineRel(0, -MazeH);

    Carve((MazeW div 10) * 5, 10 + (MazeH div 10) * 5);

    TDraw := GetTickCount - TDraw;

    TFill := GetTickCount;
    FloodFill((MazeW div 10) * 5 + 1, 11 + (MazeH div 10) * 5);
    TFill := GetTickCount - TFill;

    Delay(2000);
  until KeyPressed;
  ReadKey;
  CloseGraph;
end.
