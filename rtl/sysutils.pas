(* PASTA/80 SysUtils unit declarations *)
{$l sysutils_p.ir4}

type
  TSystemTarget = (
    SystemTargetZ80, SystemTargetEz80, SystemTarget6502, SystemTarget65816,
    SystemTargetArm64, SystemTargetRv32, SystemTargetM68k, SystemTargetBc,
    SystemTargetBc32, SystemTargetCpm, SystemTargetZx81, SystemTargetSpectrum,
    SystemTargetZxNext, SystemTargetAgon, SystemTargetSim65, SystemTargetSim65816,
    SystemTargetX16GS, SystemTargetC64, SystemTargetX16, SystemTargetVirt,
    SystemTargetWeb, SystemTargetAmiga, SystemTargetAtari
  );

(* Returns monotonic milliseconds as Real (Delphi/FPC return DWORD/Cardinal,
   which widens implicitly to Real). Store and subtract in Real for portable
   code; exact to 1 ms up to ~4.66h on 32-bit float targets (6502/65816) and
   for the full 32-bit range on 48-bit/64-bit targets. *)
function GetTickCount: Real; external 'pas_gettickcount';
function ExeExt: String; external 'pas_exeext';
function HasSystemTarget(T: TSystemTarget): Boolean; external 'pas_has_target';

function IncludeTrailingPathDelimiter(Path: String): String;
var
  L: Integer;
begin
  L := Length(Path);
  if (L > 0) and (Path[L] <> '/') and (Path[L] <> '\') and (Path[L] <> ':') then
    IncludeTrailingPathDelimiter := Path + '/'
  else
    IncludeTrailingPathDelimiter := Path;
end;

function FileExists(Name: String): Boolean;
var
  T: Text;
  Err: Byte;
begin
  {$I-}
  Assign(T, Name);
  Reset(T);
  Err := IOResult;
  if Err = 0 then
  begin
    Close(T);
    Err := IOResult;
    FileExists := True;
  end
  else
    FileExists := False;
  {$I+}
end;

function DeleteFile(Name: String): Boolean;
var
  T: Text;
  Err: Byte;
begin
  {$I-}
  Assign(T, Name);
  Erase(T);
  Err := IOResult;
  {$I+}
  DeleteFile := Err = 0;
end;
