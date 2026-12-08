program McpX16GS;

{$A+,U-}
{$define SYS_X16GS}

{$i mcp_common.inc}
{$i mcp_x16gs.inc}
{$i mcp_exec.inc}
{$i mcp_ide.inc}

begin
  RunIdeLoop;
end.
