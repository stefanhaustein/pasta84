{ report.inc - Shared assertion summary and biased exit code for selftest }

procedure ReportAssertions;
{$ifdef SYS_IR4}
var
  Code: Integer;
{$endif}
begin
  WriteLn;
  WriteLn('************************');
  WriteLn('Passed assertions: ', AssertPassed);
  WriteLn('Failed assertions: ', AssertFailed);
  WriteLn('************************');
  WriteLn;
{$ifdef SYS_IR4}
  {$ifndef OPT_PRINTER}
  Code := 100 + AssertFailed;
  if Code > 250 then
    Code := 250;
  Halt(Code);
  {$endif}
{$endif}
end;
