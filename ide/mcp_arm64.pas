program McpArm64;

{$A+,U-}
{$define SYS_ARM64}

{$i mcp_common.inc}
{$i mcp_arm64.inc}
{$i mcp_ide.inc}
{$i selftest.inc}

begin
  if (ParamCount >= 1) and (ParamStr(1) = '--selftest') then
    RunSelfTest
  else
    RunIdeLoop;
end.
