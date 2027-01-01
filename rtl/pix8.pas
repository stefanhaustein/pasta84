(* PASTA/80 8-bit indexed pixel-buffer utilities *)
{$l pix8.ir4}

const
  Pix8TransformRot90     = 1;
  Pix8TransformRot180    = 2;
  Pix8TransformRot270    = 3;
  Pix8TransformFlipX     = 4;
  Pix8TransformTranspose = 5;
  Pix8TransformFlipY     = 6;

procedure Pix8Transform(var Buf; W, H, Mode: Integer); external 'pix8transform';
procedure Pix8Remap(var Buf; Len: Integer; const Lut); external 'pix8remap';
procedure Pix8Roll(var Buf; W, H, DX, DY: Integer); external 'pix8roll';
