{ plat_amiga.inc - AmigaOS error codes and TP4 ReadKey decoding for pano }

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
    else if Ch = #27 then
      Ev := evEsc
    else if Ch = #2 then
      Ev := evCompile
    else if Ch = #18 then
      Ev := evRun
    else
      Ev := DecodeCommonKey(Ch);
  until Ev <> evNone;
  ReadKeyEvent := Ev;
end;
