(**
 * Sierpinski triangle.
 *)
program Sierpinski;

{$i graph.pas}

procedure DrawTriangle(X1, Y1, X2, Y2, X3, Y3: Integer);
begin
  MoveTo(X1, Y1);
  LineTo(X2, Y2);
  LineTo(X3, Y3);
  LineTo(X1, Y1);
end;

{$a-}
procedure DrawSierpinski(X1, Y1, X2, Y2, X3, Y3: Real; Depth: Integer);
var
  MX12, MY12, MX23, MY23, MX13, MY13: Real;
begin
  if Depth = 0 then
    DrawTriangle(Round(X1), Round(Y1), Round(X2), Round(Y2), Round(X3), Round(Y3))
  else
  begin
    MX12 := (X1 + X2) / 2;  MY12 := (Y1 + Y2) / 2;
    MX23 := (X2 + X3) / 2;  MY23 := (Y2 + Y3) / 2;
    MX13 := (X1 + X3) / 2;  MY13 := (Y1 + Y3) / 2;
    DrawSierpinski(X1,   Y1,   MX12, MY12, MX13, MY13, Depth - 1);
    DrawSierpinski(MX12, MY12, X2,   Y2,   MX23, MY23, Depth - 1);
    DrawSierpinski(MX13, MY13, MX23, MY23, X3,   Y3,   Depth - 1);
  end;
end;
{$a+}

var
  W, H, Depth: Integer;

begin
  OpenGraph(320, 240, 2);
  W := GetMaxX + 1;
  H := GetMaxY + 1;
  if H >= 360 then Depth := 6 else Depth := 5;

  DrawSierpinski(W * 0.07, H - 1, W * 0.93, H - 1, W * 0.5, 0, Depth);

  GotoXY(12, 13);
  WriteLn('Sierpinski');
  GotoXY(12, 14);
  WriteLn(' Triangle');
  ReadKey;
  CloseGraph;
end.
