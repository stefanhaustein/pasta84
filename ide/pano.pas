program Pano;

{$A+,U-}

{$i pano_head.inc}

{$ifdef SYS_IR4}
  {$i plat_agon.inc}
{$else}
  {$ifdef SYS_AGON}
    {$i plat_agon.inc}
  {$else}
    {$ifdef SYS_CPM}
      {$i plat_cpm.inc}
    {$else}
      {$error pano targets Agon or CP/M-80.}
    {$endif}
  {$endif}
{$endif}

{$i pano_tail.inc}
