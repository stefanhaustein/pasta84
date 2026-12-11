program SelftestWeb;

{$A+,U-}

{$define SYS_WEB}
{$define SYS_IR4}

{$i runner_common.inc}
{$i target_web.inc}
{$i runner_exec.inc}
{$i selftest.inc}

begin
  RunSelfTest;
end.
