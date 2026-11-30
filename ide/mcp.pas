program Mcp;

{$A+,U-}

{$i mcp_common.inc}
{$i mcp_agon.inc}
{$i mcp_ide.inc}
{$i selftest.inc}

begin
  if (ParamCount >= 1) and (ParamStr(1) = '--selftest') then
    RunSelfTest
  else
    RunIdeLoop;
end.
