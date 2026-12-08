program SelftestArm64;

{$A+,U-}
{$define SYS_ARM64}

{$i mcp_common.inc}
{$i mcp_arm64.inc}
{$i mcp_exec.inc}
{$i selftest.inc}

begin
  RunSelfTest;
end.
