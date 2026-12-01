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
    if Ch = #0 then
    begin
      Ch := ReadKey;
      case Ch of
        #71: Ev := evHome;
        #72: Ev := evUp;
        #73: Ev := evPgUp;
        #75: Ev := evLeft;
        #77: Ev := evRight;
        #79: Ev := evEnd;
        #80: Ev := evDown;
        #81: Ev := evPgDn;
        #83: Ev := evDel;
      else
        Ev := evNone;
      end;
    end
    else case Ch of
      #27: Ev := evEsc;
      #2:  Ev := evCompile;
      #18: Ev := evRun;
    else
      Ev := DecodeCommonKey(Ch);
    end;
  until Ev <> evNone;
  ReadKeyEvent := Ev;
end;
