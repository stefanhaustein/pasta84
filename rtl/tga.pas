(* PASTA/80 8-bit indexed TGA decoder declarations *)
{$l tga.ir4}

function TgaOpen(const Data): Boolean; external 'tgaopen';
function TgaWidth: Integer; external 'tgawidth';
function TgaHeight: Integer; external 'tgaheight';
function TgaFrames: Integer; external 'tgaframes';
function TgaColors: Integer; external 'tgacolors';
function TgaTrans: Integer; external 'tgatrans';
function TgaPal(var Dst): Integer; external 'tgapal';
procedure TgaRead(var Dst); external 'tgaread';
procedure TgaSkip(N: Integer); external 'tgaskip';
procedure TgaRewind; external 'tgarewind';
