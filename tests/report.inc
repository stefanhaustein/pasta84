{ report.inc - Shared assertion summary and optional SELFTEST.RES output }

procedure ReportAssertions;
{$ifdef SYS_IR4}
var
  ResFile: Text;
{$endif}
begin
  WriteLn;
  WriteLn('************************');
  WriteLn('Passed assertions: ', AssertPassed);
  WriteLn('Failed assertions: ', AssertFailed);
  WriteLn('************************');
  WriteLn;
{$ifdef SYS_IR4}
  {$i-}
  Assign(ResFile, 'SELFTEST.RES');
  Reset(ResFile);
  if IOResult = 0 then
  begin
    Close(ResFile);
    Rewrite(ResFile);
    if IOResult = 0 then
    begin
      WriteLn(ResFile, AssertPassed);
      WriteLn(ResFile, AssertFailed);
      Close(ResFile);
      if IOResult <> 0 then ;
    end;
  end;
  {$i+}
{$endif}
end;
