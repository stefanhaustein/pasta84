(* PASTA/80 Graph extensions *)
{$l graph_p.ir4}

function GetMaxX: Integer; external 'pas_getmaxx';
function GetMaxY: Integer; external 'pas_getmaxy';
procedure WaitVSync; external 'gfxvsync';
