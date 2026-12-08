program SelftestWeb;

{$A+,U-}

{$define SYS_WEB}
{$define SYS_IR4}

{$i mcp_common.inc}
{$i mcp_web.inc}
{$i mcp_exec.inc}
{$i selftest.inc}

begin
  RunSelfTest;
end.
