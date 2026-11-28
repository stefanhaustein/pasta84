program Mcp;

{$A+,U-}

{$i mcp_common.inc}

{$ifdef SYS_IR4}
  {$i mcp_agon.inc}
  {$i selftest.inc}
{$else}
  {$ifdef SYS_AGON}
    {$i mcp_agon.inc}
    {$i selftest.inc}
  {$else}
    {$ifdef SYS_CPM}
      {$i mcp_cpm.inc}
    {$else}
      {$error mcp targets Agon MOSlet or CP/M-80.}
    {$endif}
  {$endif}
{$endif}

begin
  {$ifndef SYS_CPM}
  if (ParamCount >= 1) and (ParamStr(1) = '--selftest') then
    RunSelfTest
  else
  {$endif}
    RunIdeLoop;
end.
