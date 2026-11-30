program IdeSeamTest;

{$i ../ide/ide_proto.inc}

var
  Passed, Failed: Integer;

procedure Check(Cond: Boolean; Msg: String);
begin
  if Cond then
    Inc(Passed)
  else
  begin
    Inc(Failed);
    WriteLn('FAIL: ', Msg);
  end;
end;

procedure TestReplaceExt;
begin
  Check(ReplaceExt('foo/bar.pas', '.bin') = 'foo/bar.bin', 'slash ext');
  Check(ReplaceExt('A:FOO.PAS', '.PRG') = 'A:FOO.PRG', 'drive ext');
  Check(ReplaceExt('dir/noext', '.ir4') = 'dir/noext.ir4', 'noext after slash');
  Check(ReplaceExt('sub.dir/file', '.bin') = 'sub.dir/file.bin', 'dot before slash');
  Check(ReplaceExt('A:NOEXT', '') = 'A:NOEXT', 'noext after drive');
end;

procedure TestIdeFileRoundTrip;
var
  W, R: TIdeRequest;
begin
  DeleteIfExists(TmpFile);
  Check(not FileExists(TmpFile), 'tmp deleted');
  W.Act := 'R';
  W.Src := 'demo.pas';
  W.OutBin := 'demo.bin';
  W.Row := 42;
  W.Col := 7;
  Check(WriteIdeFile(W), 'write tmp');
  Check(FileExists(TmpFile), 'tmp exists');
  Check(ReadIdeFile(R), 'read tmp');
  Check(R.Act = 'R', 'act roundtrip');
  Check(R.Src = 'demo.pas', 'src roundtrip');
  Check(R.OutBin = 'demo.bin', 'outbin roundtrip');
  Check(R.Row = 42, 'row roundtrip');
  Check(R.Col = 7, 'col roundtrip');
  DeleteIfExists(TmpFile);
  Check(not FileExists(TmpFile), 'tmp cleaned');
end;

procedure TestParseErrorLine;
var
  ErrFile: TFileName;
  ErrRow, ErrCol: Integer;
  ErrMsg: TStatusMsg;
begin
  Check(ParseErrorLine('*** Error at test.pas(12,5): Unknown id', ErrFile, ErrRow, ErrCol, ErrMsg), 'loc error');
  Check(ErrFile = 'test.pas', 'loc file');
  Check(ErrRow = 12, 'loc row');
  Check(ErrCol = 5, 'loc col');
  Check(ErrMsg = 'Unknown id', 'loc msg');

  Check(ParseErrorLine('*** Error: Missing file', ErrFile, ErrRow, ErrCol, ErrMsg), 'noloc error');
  Check(ErrFile = '', 'noloc file');
  Check(ErrRow = 0, 'noloc row');
  Check(ErrCol = 0, 'noloc col');
  Check(ErrMsg = 'Missing file', 'noloc msg');

  Check(not ParseErrorLine('Compiled ok', ErrFile, ErrRow, ErrCol, ErrMsg), 'non-error');
end;

begin
  Passed := 0;
  Failed := 0;
  TestReplaceExt;
  TestIdeFileRoundTrip;
  TestParseErrorLine;
  WriteLn('Passed assertions: ', Passed);
  WriteLn('Failed assertions: ', Failed);
  if Failed <> 0 then Halt(1);
end.
