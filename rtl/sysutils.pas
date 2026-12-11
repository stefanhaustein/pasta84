(* PASTA/80 SysUtils unit declarations *)
{$l sysutils_p.ir4}

type
  TSystemTarget = (
    stZ80, stEz80, st6502, st65816, stArm64, stRv32, stM68k, stBc, stBc32,
    stCpm, stZx81, stSpectrum, stZxNext, stAgon, stSim65, stSim65816,
    stX16GS, stC64, stX16, stVirt, stWeb, stAmiga
  );

function GetMSCount: Integer; external 'pas_getmscount';
function ExeExt: String; external 'pas_exeext';
function HasSystemTarget(T: TSystemTarget): Boolean; external 'pas_has_target';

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
