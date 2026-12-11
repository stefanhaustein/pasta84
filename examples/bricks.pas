program Bricks;

{$A+,U-}
{$i sprites.pas}
{$i sound.pas}

var
  Grid: array[0..49] of Byte;
  PadPal: array[0..2] of Byte;
  BallPal: array[0..0] of Byte;
  PadPix: array[0..143] of Byte;
  BallPix: array[0..35] of Byte;
  ClearC, ClearR, ClearStep: array[0..15] of Byte;

  Sw, Sh, Bw, Bh, TopY: Integer;
  PadW, PadH, PadX, PadY, OldPx: Integer;
  BallSz, Bx, By, Vx, Vy, OldBx, OldBy: Integer;
  Lives, Score, OldLives, OldScore, LeftCnt, BorderFlash: Integer;
  ClearHead, ClearTail, ClearCnt: Integer;
  Launched, UseSpr, UseShadow, Running: Boolean;

procedure FillRect(X, Y, W, H: Integer);
var
  I: Integer;
begin
  if (W <= 0) or (H <= 0) then Exit;
  for I := 0 to H - 1 do
  begin
    Plot(X, Y + I);
    Draw(W - 1, 0);
  end;
end;

function RowColor(R: Integer): Integer;
begin
  case R of
    0: RowColor := Red;
    1: RowColor := Magenta;
    2: RowColor := Yellow;
    3: RowColor := Green;
  else
    RowColor := Cyan;
  end;
end;

procedure DrawHud;
var
  I: Integer;
begin
  if Score <> OldScore then
  begin
    OldScore := Score;
    SetColor(Black);
    FillRect(0, 0, 32, 8);
    SetColor(White);
    GotoXY(1, 1);
    Write(Score);
  end;
  if Lives <> OldLives then
  begin
    OldLives := Lives;
    for I := 0 to 2 do
    begin
      if I < Lives then SetColor(Cyan) else SetColor(Black);
      FillRect(Sw - 16 - I * 10, 9, 5, 5);
    end;
  end;
end;

procedure InitSprites;
var
  Pw, Ph, X, Y, Col, Idx: Integer;
begin
  UseSpr := False;
  if SpriteCount < 2 then Exit;
  Pw := 24;
  Ph := 6;
  if Pw > SpriteMaxWidth then Pw := SpriteMaxWidth;
  if Ph > SpriteMaxHeight then Ph := SpriteMaxHeight;

  for Idx := 0 to Pw * Ph - 1 do
    PadPix[Idx] := 0;

  for Y := 0 to Ph - 1 do
    for X := 0 to Pw - 1 do
      if not (((X < 2) or (X >= Pw - 2)) and ((Y = 0) or (Y = Ph - 1))) then
      begin
        Col := 2;
        if Y = 1 then Col := 3;
        if (X < 4) or (X >= Pw - 4) then Col := 1;
        PadPix[Y * Pw + X] := Col;
      end;

  for Idx := 0 to 35 do
    BallPix[Idx] := 0;

  for Y := 0 to 5 do
    for X := 0 to 5 do
      if not (((X = 0) or (X = 5)) and ((Y = 0) or (Y = 5))) and
         not ((X = 1) and (Y = 1)) then
        BallPix[Y * 6 + X] := 1;

  PadPal[0] := Red;
  PadPal[1] := White;
  PadPal[2] := 15;
  BallPal[0] := 15;

  if not DefineSprite(0, Pw, Ph, PadPix, PadPal, 3) then Exit;
  if not DefineSprite(1, 6, 6, BallPix, BallPal, 1) then Exit;

  SetSprite(0, 1);
  SetSprite(1, 0);
  ShowSprite(0, True);
  ShowSprite(1, True);

  UseShadow := False;
  if SpriteCount >= 4 then
  begin
    for Y := 0 to Ph - 1 do
      for X := 0 to Pw - 1 do
        if ((X + Y) and 1) <> 0 then
          PadPix[Y * Pw + X] := 0;
    for Y := 0 to 5 do
      for X := 0 to 5 do
        if ((X + Y) and 1) <> 0 then
          BallPix[Y * 6 + X] := 0;
    BallPal[0] := Black;
    if DefineSprite(2, Pw, Ph, PadPix, BallPal, 1) and
       DefineSprite(3, 6, 6, BallPix, BallPal, 1) then
    begin
      SetSprite(2, 3);
      SetSprite(3, 2);
      ShowSprite(2, True);
      ShowSprite(3, True);
      UseShadow := True;
    end;
  end;

  PadW := Pw;
  PadH := Ph;
  BallSz := 6;
  UseSpr := True;
end;

procedure DrawCyberGrid;
var
  YBot, Y, C, X, Xb, MidX: Integer;
begin
  if not UseSpr then Exit;
  SetColor(Green);
  YBot := Sh - 14;
  Y := TopY;
  while Y <= YBot do
  begin
    Plot(0, Y);
    Draw(Bw * 10 - 1, 0);
    if Y < TopY + 5 * Bh then Inc(Y, Bh) else Inc(Y, Bh * 2);
  end;
  for C := 0 to 9 do
  begin
    X := C * Bw;
    Plot(X, TopY);
    Draw(0, YBot - TopY);
  end;
  Plot(Bw * 10 - 1, TopY);
  Draw(0, YBot - TopY);

  { Perspective cyber floor }
  MidX := Sw div 2;
  Plot(0, YBot + 4);
  Draw(Sw - 1, 0);
  Plot(0, YBot + 9);
  Draw(Sw - 1, 0);
  Plot(0, Sh - 1);
  Draw(Sw - 1, 0);
  for C := 0 to 10 do
  begin
    if C < 10 then X := C * Bw else X := Bw * 10 - 1;
    Xb := MidX + ((X - MidX) * 13) div 10;
    if Xb < 0 then Xb := 0;
    if Xb >= Sw then Xb := Sw - 1;
    Plot(X, YBot);
    Draw(Xb - X, (Sh - 1) - YBot);
  end;
end;

procedure DrawBrick(C, R: Integer; Alive: Boolean);
var
  X0, Y0: Integer;
begin
  X0 := C * Bw;
  Y0 := TopY + R * Bh;
  if Alive then
  begin
    SetColor(RowColor(R));
    FillRect(X0 + 1, Y0 + 1, Bw - 2, Bh - 2);
    { 1px bottom-right bevel notch inside the brick's own color cell }
    SetColor(Black);
    Plot(X0 + Bw - 2, Y0 + 1);
    Draw(0, Bh - 3);
    Plot(X0 + 1, Y0 + Bh - 2);
    Draw(Bw - 3, 0);
  end
  else
  begin
    SetColor(Black);
    FillRect(X0 + 1, Y0 + 1, Bw - 2, Bh - 2);
    if UseSpr then
    begin
      SetColor(Green);
      Plot(X0, Y0);
      Draw(Bw - 1, 0);
      Plot(X0, Y0);
      Draw(0, Bh - 1);
    end;
  end;
end;

procedure EnqueueClear(C, R: Integer);
begin
  if ClearCnt >= 16 then
  begin
    DrawBrick(C, R, False);
    Exit;
  end;
  ClearC[ClearTail] := C;
  ClearR[ClearTail] := R;
  ClearStep[ClearTail] := 0;
  ClearTail := (ClearTail + 1) and 15;
  Inc(ClearCnt);
end;

procedure ClearBrickRow(X0, Y0, RowOff: Integer);
begin
  if (RowOff >= 1) and (RowOff <= Bh - 2) then
  begin
    Plot(X0 + 1, Y0 + RowOff);
    Draw(Bw - 3, 0);
  end;
end;

procedure StepClearQueue;
var
  C, R, St, X0, Y0, I: Integer;
begin
  if ClearCnt = 0 then Exit;
  C := ClearC[ClearHead];
  R := ClearR[ClearHead];
  St := ClearStep[ClearHead];
  X0 := C * Bw;
  Y0 := TopY + R * Bh;

  if St < 4 then
  begin
    SetColor(Black);
    case St of
      0: begin
           ClearBrickRow(X0, Y0, 1);
           ClearBrickRow(X0, Y0, 5);
         end;
      1: begin
           ClearBrickRow(X0, Y0, 3);
           ClearBrickRow(X0, Y0, 7);
         end;
      2: begin
           ClearBrickRow(X0, Y0, 2);
           ClearBrickRow(X0, Y0, 6);
         end;
      3: begin
           ClearBrickRow(X0, Y0, 4);
           I := 8;
           while I <= Bh - 2 do
           begin
             ClearBrickRow(X0, Y0, I);
             Inc(I);
           end;
         end;
    end;
    if (St = 3) and (not UseSpr) then
    begin
      ClearHead := (ClearHead + 1) and 15;
      Dec(ClearCnt);
    end
    else
      ClearStep[ClearHead] := St + 1;
    Exit;
  end;

  SetColor(Green);
  Plot(X0, Y0);
  Draw(Bw - 1, 0);
  Plot(X0, Y0);
  Draw(0, Bh - 1);
  ClearHead := (ClearHead + 1) and 15;
  Dec(ClearCnt);
end;

procedure ResetBricks;
var
  R, C: Integer;
begin
  ClearHead := 0;
  ClearTail := 0;
  ClearCnt := 0;
  LeftCnt := 0;
  for R := 0 to 4 do
    for C := 0 to 9 do
    begin
      Grid[R * 10 + C] := 1;
      DrawBrick(C, R, True);
      Inc(LeftCnt);
    end;
end;

procedure ResetBall;
begin
  Launched := False;
  Bx := (PadX + (PadW div 2) - (BallSz div 2)) shl 4;
  By := (PadY - BallSz - 1) shl 4;
  Vx := 28;
  Vy := -48;
end;

procedure DrawActors;
var
  Sx, Sy: Integer;
begin
  Sx := Bx shr 4;
  Sy := By shr 4;
  if UseSpr then
  begin
    MoveSprite(0, Sx, Sy);
    MoveSprite(1, PadX, PadY);
    if UseShadow then
    begin
      MoveSprite(2, Sx + 4, Sy + 4);
      MoveSprite(3, PadX + 4, PadY + 3);
    end;
    Exit;
  end;
  if OldPx >= 0 then
  begin
    SetColor(Black);
    FillRect(OldPx, PadY, PadW, PadH);
    FillRect(OldBx, OldBy, BallSz, BallSz);
  end;
  SetColor(White);
  FillRect(PadX, PadY, PadW, PadH);
  SetColor(Cyan);
  FillRect(Sx, Sy, BallSz, BallSz);
  OldPx := PadX;
  OldBx := Sx;
  OldBy := Sy;
end;

procedure HitBricks;
var
  Sx, Sy, Cx, Cy, R, C, Idx: Integer;
begin
  Sx := Bx shr 4;
  Sy := By shr 4;
  Cx := Sx + (BallSz div 2);
  Cy := Sy + (BallSz div 2);
  if Cy < TopY then Exit;
  R := (Cy - TopY) div Bh;
  if (R < 0) or (R > 4) then Exit;
  C := Cx div Bw;
  if (C < 0) or (C > 9) then Exit;
  Idx := R * 10 + C;
  if Grid[Idx] = 0 then Exit;
  Grid[Idx] := 0;
  EnqueueClear(C, R);
  Vy := -Vy;
  Dec(LeftCnt);
  Inc(Score, (5 - R) * 10);
  Border(RowColor(R));
  BorderFlash := 2;
  SfxPlay(0, 440 + (4 - R) * 110, 12, 0, 50);
  if LeftCnt = 0 then
  begin
    ResetBricks;
    ResetBall;
  end;
end;

procedure StepBall;
var
  Sx, Sy: Integer;
begin
  if not Launched then
  begin
    Bx := (PadX + (PadW div 2) - (BallSz div 2)) shl 4;
    By := (PadY - BallSz - 1) shl 4;
    Exit;
  end;
  Inc(Bx, Vx);
  Inc(By, Vy);
  Sx := Bx shr 4;
  Sy := By shr 4;
  if (Bx <= 0) and (Vx < 0) then
  begin
    Bx := 0;
    Vx := -Vx;
    SfxPlay(0, 330, 8, 0, 30);
  end;
  if (Bx >= ((Sw - BallSz) shl 4)) and (Vx > 0) then
  begin
    Bx := (Sw - BallSz) shl 4;
    Vx := -Vx;
    SfxPlay(0, 330, 8, 0, 30);
  end;
  if (By <= 0) and (Vy < 0) then
  begin
    By := 0;
    Vy := -Vy;
    SfxPlay(0, 330, 8, 0, 30);
  end;
  if (Vy > 0) and (Sy + BallSz >= PadY) and (Sy <= PadY + PadH) then
    if (Sx + BallSz >= PadX) and (Sx <= PadX + PadW) then
    begin
      By := (PadY - BallSz - 1) shl 4;
      Vy := -Vy;
      Vx := ((Sx + (BallSz div 2)) - (PadX + (PadW div 2))) * 3;
      if Vx = 0 then Vx := 8;
      SfxPlay(0, 660, 12, 2, 45);
    end;
  HitBricks;
  if (By shr 4) >= Sh then
  begin
    Dec(Lives);
    Border(Red);
    BorderFlash := 4;
    SfxPlay(0, 150, 14, 1, 180);
    if Lives <= 0 then
    begin
      Lives := 3;
      Score := 0;
      ResetBricks;
    end;
    DrawHud;
    ResetBall;
  end;
end;

var
  Ch: Char;
begin
  SetGraphMode(2);
  TextBackground(Black);
  ClrScr;
  Sw := GraphWidth;
  Sh := GraphHeight;
  Bw := Sw div 10;
  Bh := (Sh div 24) and (not 7);
  if Bh < 2 then Bh := 2;
  TopY := ((Sh div 10) + 7) and (not 7);
  PadW := Sw div 8;
  if PadW < 6 then PadW := 6;
  PadH := 4;
  BallSz := 4;

  InitSprites;
  PadX := (Sw - PadW) div 2;
  PadY := Sh - PadH - 6;
  OldPx := -1;
  Lives := 3;
  Score := 0;
  OldLives := -1;
  OldScore := -1;
  BorderFlash := 0;
  Border(Black);
  DrawCyberGrid;
  DrawHud;
  ResetBricks;
  ResetBall;

  Running := True;
  while Running do
  begin
    while KeyPressed do
    begin
      Ch := ReadKey;
      if (Ch = 'a') or (Ch = 'A') or (Ch = ',') or (Ch = #8) or (Ch = #157) then
        Dec(PadX, 8)
      else if (Ch = 'd') or (Ch = 'D') or (Ch = '.') or (Ch = #21) or (Ch = #29) then
        Inc(PadX, 8)
      else if Ch = ' ' then
      begin
        if not Launched then
        begin
          Launched := True;
          SfxPlay(0, 880, 10, 0, 40);
        end;
      end
      else if (Ch = 'q') or (Ch = 'Q') or (Ch = #27) then
        Running := False;
    end;
    if PadX < 0 then PadX := 0;
    if PadX > Sw - PadW then PadX := Sw - PadW;
    StepBall;
    DrawActors;
    if ClearCnt > 0 then
      StepClearQueue
    else if (Score <> OldScore) or (Lives <> OldLives) then
      DrawHud;
    if BorderFlash > 0 then
    begin
      Dec(BorderFlash);
      if BorderFlash = 0 then Border(Black);
    end;
    SfxTick;
    WaitVSync;
  end;

  SfxStop(0);
  Border(Black);
  if UseSpr then
  begin
    ShowSprite(0, False);
    ShowSprite(1, False);
    if UseShadow then
    begin
      ShowSprite(2, False);
      ShowSprite(3, False);
    end;
  end;
  SetGraphMode(0);
end.
