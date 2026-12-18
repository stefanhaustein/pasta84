(* PASTA/80 Mouse unit declarations (Free Pascal Mouse API subset) *)
{$l mouse_p.ir4}

const
  MouseLeftButton   = 1;
  MouseRightButton  = 2;
  MouseMiddleButton = 4;

  MouseActionDown   = 1;
  MouseActionUp     = 2;
  MouseActionMove   = 4;

type
  TMouseEvent = record
    Buttons: Integer;
    X, Y: Integer;
    Action: Integer;
  end;

var
  __PrevMouseBtn: Integer;
  __PrevMouseX: Integer;
  __PrevMouseY: Integer;

function DetectMouse: Byte; external 'pas_detectmouse';
procedure __InitMouse; external 'pas_initmouse';
procedure DoneMouse; external 'pas_donemouse';
function GetMouseX: Integer; external 'pas_getmousex';
function GetMouseY: Integer; external 'pas_getmousey';
function GetMouseButtons: Integer; external 'pas_getmousebuttons';
procedure GetMouseState(var X, Y, Buttons: Integer); external 'pas_getmousestate';

procedure InitMouse;
begin
  __PrevMouseBtn := 0;
  __PrevMouseX := -1;
  __PrevMouseY := -1;
  __InitMouse;
end;

procedure GetMouseEvent(var MouseEvent: TMouseEvent);
var
  Btn, MX, MY: Integer;
begin
  Btn := GetMouseButtons;
  MX := GetMouseX;
  MY := GetMouseY;
  MouseEvent.Buttons := Btn;
  MouseEvent.X := MX;
  MouseEvent.Y := MY;
  if Btn > __PrevMouseBtn then
    MouseEvent.Action := MouseActionDown
  else if Btn < __PrevMouseBtn then
    MouseEvent.Action := MouseActionUp
  else if (MX <> __PrevMouseX) or (MY <> __PrevMouseY) then
    MouseEvent.Action := MouseActionMove
  else
    MouseEvent.Action := 0;
  __PrevMouseBtn := Btn;
  __PrevMouseX := MX;
  __PrevMouseY := MY;
end;

function PollMouseEvent(var MouseEvent: TMouseEvent): Boolean;
var
  Btn, MX, MY: Integer;
begin
  Btn := GetMouseButtons;
  MX := GetMouseX;
  MY := GetMouseY;
  if (Btn <> __PrevMouseBtn) or (MX <> __PrevMouseX) or (MY <> __PrevMouseY) then
  begin
    GetMouseEvent(MouseEvent);
    PollMouseEvent := True;
  end
  else
    PollMouseEvent := False;
end;
