PROGRAM SpeedTest;
VAR
  i, j, x: INTEGER;
BEGIN
  writeln ('Test starting');
  x := 1;
  FOR i := 1 TO 180 DO
    FOR j := 1 TO 300 DO BEGIN
      x := x + 3;
      x := x * 2;
      x := x DIV 3;
      x := x - 1;
    END;
  writeln ('Test ended');
END.
