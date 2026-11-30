{ plat_cpm.inc - CP/M-80 error codes and VT52/CSI key decoding for pano }

const
  ErrFileNotFound = 255;
  HasIdeRunner    = False;

function ReadEscByte(var C: Char): Boolean;
begin
  if not KeyPressed then Delay(20);
  if not KeyPressed then
  begin
    ReadEscByte := False;
    Exit;
  end;
  C := ReadKey;
  ReadEscByte := True;
end;

function CsiFinal(C: Char): Integer;
begin
  case C of
    'A': CsiFinal := evUp;
    'B': CsiFinal := evDown;
    'C': CsiFinal := evRight;
    'D': CsiFinal := evLeft;
    'H': CsiFinal := evHome;
    'F': CsiFinal := evEnd;
  else
    CsiFinal := evNone;
  end;
end;

function ReadKeyEvent(var Ch: Char): Integer;
var
  C1, C2, C3: Char;
  Ev: Integer;
begin
  Ch := ReadKey;

  if Ch = #27 then
  begin
    if not ReadEscByte(C1) then
    begin
      ReadKeyEvent := evEsc;
      Exit;
    end;
    Ev := evNone;
    if C1 = '[' then
    begin
      if ReadEscByte(C2) then
      begin
        if (C2 = '3') or (C2 = '5') or (C2 = '6') then
        begin
          if ReadEscByte(C3) and (C3 = '~') then
          begin
            if C2 = '3' then Ev := evDel
            else if C2 = '5' then Ev := evPgUp
            else Ev := evPgDn;
          end;
        end
        else
          Ev := CsiFinal(C2);
      end;
    end
    else if (C1 >= 'A') and (C1 <= 'D') then
      Ev := CsiFinal(C1);
    ReadKeyEvent := Ev;
    Exit;
  end;

  if Ch = #2 then
    ReadKeyEvent := evCompile
  else if Ch = #18 then
    ReadKeyEvent := evRun
  else
    ReadKeyEvent := DecodeCommonKey(Ch);
end;
