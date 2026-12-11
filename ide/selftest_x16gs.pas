program SelftestX16GS;

{$A+,U-}
{$define SYS_X16GS}

{$i runner_common.inc}
{$i target_x16gs.inc}
{$i runner_exec.inc}
{$i selftest.inc}

begin
  RunSelfTest;
end.
