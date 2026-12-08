program SelftestAmiga;

{$A+,U-}
{$define SYS_AMIGA}

{$i mcp_common.inc}
{$i mcp_amiga.inc}
{$i mcp_exec.inc}
{$i selftest.inc}

begin
  RunSelfTest;
end.
