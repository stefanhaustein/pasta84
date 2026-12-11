program SelftestAmiga;

{$A+,U-}
{$define SYS_AMIGA}

{$i runner_common.inc}
{$i target_amiga.inc}
{$i runner_exec.inc}
{$i selftest.inc}

begin
  RunSelfTest;
end.
