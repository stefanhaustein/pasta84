program McpArm64;

{$A+,U-}
{$define SYS_ARM64}

{$i mcp_common.inc}
{$i mcp_arm64.inc}
{$i mcp_exec.inc}
{$i mcp_ide.inc}

begin
  RunIdeLoop;
end.
