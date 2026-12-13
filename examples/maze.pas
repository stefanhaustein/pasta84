program Maze;

{$ifdef SYS_CPM}
  {$error Agon or ZX Spectrum 48K/128K/Next required.}
{$endif}

{$a-,k-}
{$i sysutils.pas}
{$i graph.pas}

const
  DX: array[0..3] of Integer = (5, -5, 0, 0);
  DY: array[0..3] of Integer = (0, 0, 5, -5);

var
  SX, SY, SSeen: array[0..1699] of Byte;

procedure Carve(StartX, StartY: Integer);
var
  SP, X, Y, NX, NY, D, Bit: Integer;
begin
  SP := 0;
  SX[0] := StartX;
  SY[0] := StartY;
  SSeen[0] := 0;
  PutPixel(StartX, StartY, White);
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

begin
  Randomize;

  TDraw := 0.0;
  TFill := 0.0;

  repeat
    ClrScr;
    (* On the Agon, the VDP fills asynchronously, so there's nothing to measure. *)
    Write('Draw: ', TDraw:5:0, ' ms    Fill: ', TFill:5:0, ' ms');

    TDraw := GetTickCount;

    MoveTo(0, 10);
    LineRel(255, 0);
    LineRel(0, 165);
    LineRel(-255, 0);
    LineRel(0, -165);

    Carve(125, 85);

    TDraw := GetTickCount - TDraw;

    TFill := GetTickCount;
    FloodFill(126, 86);
    TFill := GetTickCount - TFill;

    Delay(2000);
  until KeyPressed;
end.
