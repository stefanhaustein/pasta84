(**
 * Mandelbrot set generator adapted from an article by Markus Lautenbacher in
 * MC magazine 12/1986.
 *
 * This is a monochrome version that should work on all targets capable of
 * outputting graphics.
 *)
program Mandelbrot;

{$i graph.pas}

var
  X, Y, OldX, OldY, ReC, ImC, DC: Real;
  K, L, N, W, HalfH, MaxCol: Integer;

begin
  OpenGraph(320, 240, 64);
  W := GetMaxX + 1;
  HalfH := (GetMaxY + 1) div 2;
  MaxCol := GetMaxColor;
  if MaxCol <= 1 then SetColor(MaxCol);
  DC := 3.0 / W;
  for K := 0 to W - 1 do
  begin
    ReC := -2.25 + K * DC;

    for L := 0 to HalfH - 1 do
    begin
      ImC := L * DC;
      X := 0; Y := 0;
      N := 0;

      repeat
        OldX := X; OldY := Y;
        X := Sqr(OldX) - Sqr(OldY) + ReC;
        Y := 2 * OldX * OldY + ImC;
        N := N + 1;
      until (N > 100) or ((Sqr(X) + Sqr(Y)) > 100);

      if MaxCol > 1 then
      begin
        if N <= 100 then
        begin
          SetColor(1 + (N mod MaxCol));
          PutPixel(K, HalfH + L, GetColor);
          PutPixel(K, HalfH - L, GetColor);
        end;
      end
      else if N > 100 then
      begin
        PutPixel(K, HalfH + L, MaxCol);
        PutPixel(K, HalfH - L, MaxCol);
      end;
    end;
  end;
  ReadKey;
  CloseGraph;
end.
