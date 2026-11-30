{ plat_x16gs.inc - Commander X16GS error codes and PETSCII key decoding for pano }

const
  ErrFileNotFound = 1;
  HasIdeRunner    = True;

function ReadKeyEvent(var Ch: Char): Integer;
var
  Ev: Integer;
begin
  repeat
    Ch := ReadKey;
    case Ch of
      #145: Ev := evUp;
      #17:  Ev := evDown;
      #157: Ev := evLeft;
      #29:  Ev := evRight;
      #19:  Ev := evHome;
      #20:  Ev := evBacksp;
      #27:  Ev := evEsc;
      #2:   Ev := evCompile;
      #18:  Ev := evRun;
    else
      Ev := DecodeCommonKey(Ch);
    end;
  until Ev <> evNone;
  ReadKeyEvent := Ev;
end;
