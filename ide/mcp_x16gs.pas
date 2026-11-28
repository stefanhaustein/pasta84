program McpX16GS;

{$A+,U-}

{$i mcp_common.inc}
{$i mcp_x16gs.inc}
{$i selftest.inc}

begin
  if (ParamCount >= 1) and (ParamStr(1) = '--selftest') then
    RunSelfTest
  else
    RunIdeLoop;
end.
