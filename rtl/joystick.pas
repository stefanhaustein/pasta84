(* PASTA/80 Joystick / Gamepad declarations *)
{$l joystick.ir4}

const
  JoyUp       = 1;
  JoyDown     = 2;
  JoyLeft     = 4;
  JoyRight    = 8;
  JoyFire     = 16;
  JoyBtn1     = 16;
  JoyBtn2     = 32;
  JoySelect   = 64;
  JoyStart    = 128;
  JoyKeyboard = -1;

function JoyCount: Integer; external 'joycount';
function JoyState(Port: Integer): Integer; external 'joystate';
