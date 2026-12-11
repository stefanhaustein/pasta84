program SelftestArm64;

{$A+,U-}
{$define SYS_ARM64}

{$i runner_common.inc}
{$i target_arm64.inc}
{$i runner_exec.inc}
{$i selftest.inc}

begin
  RunSelfTest;
end.
