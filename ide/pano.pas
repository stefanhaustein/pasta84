program Pano;

{$A+,U-}

{$i pano_head.inc}

{$ifdef SYS_CPM}
  {$i plat_cpm.inc}
{$else}
  {$i plat_agon.inc}
{$endif}

{$i pano_tail.inc}
