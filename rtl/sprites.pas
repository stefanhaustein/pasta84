(* PASTA/80 Hardware Sprite declarations *)
{$l graph_p.ir4}

function SpriteCount: Integer; external 'pas_spr_count';
function SpriteImgCount: Integer; external 'pas_spr_imgcount';
function SpriteMaxWidth: Integer; external 'pas_spr_maxw';
function SpriteMaxHeight: Integer; external 'pas_spr_maxh';
function DefineSprite(Img, W, H: Integer; var Data, Pal; NColors: Integer): Boolean; external 'pas_spr_define';
procedure SetSprite(Id, Img: Integer); external 'sprset';
procedure MoveSprite(Id, X, Y: Integer); external 'sprpos';
procedure ShowSprite(Id: Integer; Visible: Boolean); external 'pas_spr_show';
