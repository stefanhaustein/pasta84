(**
 * Conversion of a Python program written by Mike Markowski, which itself is
 * a conversion of the two original BASIC programs by Charles Bachand (Analog
 * Computing, issue 7, 1982) and David Cox (Compute Magazine, issue 10, 1981).
 *
 * As an improvement, this version draws the slices front-to-back and keeps
 * track of the highest pixel drawn per x-value so far. That way it can avoid
 * having to erase existing content. It's also nicer to look at. :)
 *
 * This is a monochrome version that should work on all targets capable of
 * outputting graphics.
 *)
program Hat;

{$i graph.pas}

const
  { Original values from Commodore PET ad }
  x0              = 320; // Screen res math originally targeted
  y0              = 200; // Radius of hat
  r0              = 144; // Height of hat
  h0              = 56;  // Number of slices, 2x64 total
  n0              = 64;  // Max angle of sinusoidal to revolve, 270 deg
  nSlices         = 32;  // Half the number of slices

var
  { Working variables from Python version }
  a0              : real;
  hatHgt, hatRad  : real;
  stagger, xf     : real;
  zSlice, stepZ   : real;
  z               : real;
  xl, x           : integer;
  xt, y           : real;
  x1, y1          : integer;

  { New variables for Pascal conversion }
  scrX, scrY, i   : Integer;
  MaxCol, WhiteCol: Integer;
  Colors          : array[0..3] of Integer;
  zz, szx, szy    : Real;                   // For optimization
  Watermarks      : array[0..1023] of Integer; // Highest pixel drawn per x-value
  Count           : Byte;                   // Stripe counter

begin
  OpenGraph(320, 240, 64);
  MaxCol := GetMaxColor;
  WhiteCol := RGBToColor(255, 255, 255);
  Colors[0] := RGBToColor(255, 85, 85);
  Colors[1] := RGBToColor(255, 255, 85);
  Colors[2] := RGBToColor(85, 255, 85);
  Colors[3] := RGBToColor(85, 255, 255);
  SetColor(WhiteCol);
  scrX := GetMaxX + 1;
  scrY := GetMaxY + 1;
  if scrX > 1024 then scrX := 1024;
  for i := 0 to scrX - 1 do
    Watermarks[i] := scrY;
  Count := 0;

  { Set values for our size of hat }
  a0      := 3.0 * Pi / 2.0;
  hatHgt  := h0 / y0 * scrY;
  hatRad  := r0 / x0 * scrX;
  stagger := n0 / x0 * scrX;
  xf      := a0 / hatRad;
  stepZ  := 1.0 / nSlices;
  zSlice := 1.0;

  { Slices, front to back }
  while zSlice > -1.0 do
  begin
    if MaxCol > 1 then
      SetColor(Colors[Count and 3]);
    z  := zSlice * hatRad;                    // -hatRad to hatRad
    zz := z * z;                              // Common subexpression
    xl := Round(Sqrt(hatRad * hatRad - zz));  // Endpoints of hat, this slice
    szx := stagger * zSlice + scrX / 2.0;     // Common subexpression
    szy := stagger * zSlice - scrY / 2.0;     // Common subexpression

    { Step through points on slice }
    for x := -xl to xl do
    begin
      xt := xf * Sqrt(x * x + zz);            // Dist along hat's sinusoid
      y  := (Sin(xt) + 
            0.4 * Sin(xt * 3.0)) * hatHgt;    // Point on surface of hat

      { Stagger layer for fake 3d }
      x1 := Round(x + szx);
      y1 := Round(scrY - (y - szy));          // Flip vertically

      if (x1 >= 0) and (x1 < scrX) and (y1 >= 0) and (y1 < Watermarks[x1]) then
      begin
        if MaxCol > 1 then
        begin
          PutPixel(x1, y1, WhiteCol);
          if (Watermarks[x1] < scrY) and (y1 + 1 < Watermarks[x1]) then
            Line(x1, y1 + 1, x1, Watermarks[x1] - 1);
        end
        else if Odd(Count) and (Watermarks[x1] < scrY) then
          Line(x1, y1, x1, Watermarks[x1] - 1)
        else
          PutPixel(x1, y1, WhiteCol);
        Watermarks[x1] := y1;
      end;
    end;

    zSlice := zSlice - stepZ;                 // Next slice
    Inc(Count);
  end;

  ReadKey;
  CloseGraph;
end.
