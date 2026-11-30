program McpX16GS;

{$A+,U-}
{$define SYS_X16GS}

{$i mcp_common.inc}
{$i mcp_x16gs.inc}
{$i mcp_ide.inc}
{$i selftest.inc}

begin
  if (ParamCount >= 1) and (ParamStr(1) = '--selftest') then
    RunSelfTest
  else
    RunIdeLoop;
end.
