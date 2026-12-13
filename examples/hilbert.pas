(**
 * Hilbert curve via recursive Turtle graphics.
 *)
program Hilbert;

{$a-}
{$i graph.pas}

var
  W, H, StartX, StartY, Step: Integer;

procedure Recurse(N, DX, DY : Integer);
begin
  if N > 0 then
  begin
    Recurse(N - 1,  DY,  DX); LineRel( DX,  DY);
    Recurse(N - 1,  DX,  DY); LineRel( DY,  DX);
    Recurse(N - 1,  DX,  DY); LineRel(-DX, -DY);
    Recurse(N - 1, -DY, -DX)
  end
end;

begin
  OpenGraph(320, 240, 2);
  W := GetMaxX + 1;
  H := GetMaxY + 1;
  Step := (H - 16) div 31;
  if Step < 1 then Step := 1;
  StartX := (W - 31 * Step) div 2;
  StartY := (H - 31 * Step) div 2;
  MoveTo(StartX, StartY);
  Recurse(5, Step, 0);
  ReadKey;
  CloseGraph;
end.