program Tela;

{$A+,U-}
{$i graph.pas}
{$i mouse.pas}
{$i sysutils.pas}
{$i pix8.pas}
{$i tga.pas}

const
  MaxPixels   = 8192;
  MaxTgaBytes = 9500;
  MaxDim      = 64;
  DefPalR: array[0..15] of Byte = (
      0, 170,   0, 170,   0, 170,   0, 170,
     85, 255,  85, 255,  85, 255,  85, 255
  );
  DefPalG: array[0..15] of Byte = (
      0,   0, 170,  85,   0,   0, 170, 170,
     85,  85, 255, 255,  85,  85, 255, 255
  );
  DefPalB: array[0..15] of Byte = (
      0,   0,   0,   0, 170, 170, 170, 170,
     85,  85,  85,  85, 255, 255, 255, 255
  );
  C64PalR: array[0..15] of Byte = (
      0, 255, 136,  80, 184,  68,  44, 238,
    180, 100, 224,  68, 120, 128, 108, 180
  );
  C64PalG: array[0..15] of Byte = (
      0, 255,  24, 210,  60, 180,  44, 238,
    104,  64, 108,  68, 120, 255, 108, 180
  );
  C64PalB: array[0..15] of Byte = (
      0, 255,  24, 204, 192,  68, 168, 119,
     40,   0, 108,  68, 120, 128, 240, 180
  );

var
  PalR, PalG, PalB: array[0..15] of Byte;
  DispCol, C64DispCol, SpecDispCol: array[0..15] of Integer;
  PalDepth: Integer;
  DirectColor, CanEditPal, IsolatedUi, HaveTargetPal: Boolean;
  UiBg, UiMid, UiFg: Integer;
  Pixels: array[0..8191] of Byte;
  TempBuf: array[0..9499] of Byte;
  FileName: String[64];
  StatusMsg: String[40];
  ScrW, ScrH: Integer;
  GridX, GridY, CellSize: Integer;
  PrevX, PrevY, PrevPad, PalX, PalY, PalCell: Integer;
  StatusY, BtnX, BtnY: Integer;
  ShowPreview, ShowC64, ShowSpec: Boolean;
  FrameW, FrameH, NumFrames, CurFrame: Integer;
  CurX, CurY, CurColor, BgColor, TransCol, PrevBtn: Integer;
  Dirty, Playing, HasMouse, Running, EditingColor, UndoWasDirty, PalFocus: Boolean;
  EditCh, UndoIdx, UndoR, UndoG, UndoB: Integer;
  PlayFrame, PrevFrame: Integer;
  LastAnimMs: Real;

function FrameBytes: Integer;
begin
  FrameBytes := FrameW * FrameH;
end;

function MaxFrames: Integer;
begin
  MaxFrames := MaxPixels div FrameBytes;
end;

function MaxFrameH: Integer;
begin
  MaxFrameH := (ScrH - 16) div 2;
end;

function PreviewPixelCol(Col: Integer): Integer;
begin
  if (TransCol >= 0) and (Col = TransCol) then
    PreviewPixelCol := DispCol[BgColor and 15]
  else
    PreviewPixelCol := DispCol[Col and 15];
end;

function EraseCol: Integer;
begin
  if TransCol >= 0 then
    EraseCol := TransCol
  else
    EraseCol := BgColor;
end;

procedure ClearAllPixels;
var
  I: Integer;
begin
  for I := 0 to MaxPixels - 1 do
    Pixels[I] := 0;
end;

procedure DrawRect(X, Y, W, H, Col: Integer);
begin
  if (W <= 0) or (H <= 0) then Exit;
  SetColor(Col);
  Rectangle(X, Y, X + W - 1, Y + H - 1);
end;

procedure FillBox(X, Y, W, H, Col: Integer);
begin
  if (W <= 0) or (H <= 0) then Exit;
  SetFillStyle(SolidFill, Col);
  Bar(X, Y, X + W - 1, Y + H - 1);
end;

function StepChan(Val, Delta: Integer): Integer;
var
  V: Integer;
begin
  if Delta > 1 then
  begin
    if Val >= 255 then V := 255
    else V := ((Val div 17) + 1) * 17;
  end
  else if Delta < -1 then
  begin
    if Val <= 0 then V := 0
    else V := ((Val - 1) div 17) * 17;
  end
  else
  begin
    V := Val + Delta;
    if V < 0 then V := 0;
    if V > 255 then V := 255;
  end;
  StepChan := V;
end;

procedure DrawHexByte(X, Y, V: Integer);
const
  HexChars: String[16] = '0123456789ABCDEF';
var
  S: String[2];
begin
  SetLength(S, 2);
  S[1] := HexChars[((V shr 4) and 15) + 1];
  S[2] := HexChars[(V and 15) + 1];
  OutTextXY(X, Y, S);
end;

function CanSetPalette(Idx, R, G, B: Integer): Boolean;
var
  I, L, MinL, MaxL: Integer;
begin
  if IsolatedUi then
  begin
    CanSetPalette := True;
    Exit;
  end;
  MinL := 1000;
  MaxL := -1;
  for I := 0 to 15 do
  begin
    if I = Idx then
      L := R + G + B
    else
      L := Integer(PalR[I]) + Integer(PalG[I]) + Integer(PalB[I]);
    if L < MinL then MinL := L;
    if L > MaxL then MaxL := L;
  end;
  CanSetPalette := (MaxL - MinL) >= 180;
end;

function UpdateUiColors: Boolean;
var
  I, L, MinL, MaxL, TargetL, Diff, Sat, Score, BestScore: Integer;
  R, G, B, Mn, Mx: Integer;
  NewBg, NewMid, NewFg: Integer;
begin
  if IsolatedUi then
  begin
    UpdateUiColors := False;
    Exit;
  end;
  NewBg := 0;
  NewFg := 0;
  MinL := 1000;
  MaxL := -1;
  for I := 0 to 15 do
  begin
    L := Integer(PalR[I]) + Integer(PalG[I]) + Integer(PalB[I]);
    if L < MinL then
    begin
      MinL := L;
      NewBg := I;
    end;
    if L > MaxL then
    begin
      MaxL := L;
      NewFg := I;
    end;
  end;
  if NewFg = NewBg then NewFg := (NewBg + 1) and 15;
  TargetL := MinL + (MaxL - MinL) div 3;
  NewMid := NewFg;
  BestScore := 32767;
  for I := 0 to 15 do
    if (I <> NewBg) and (I <> NewFg) then
    begin
      R := PalR[I]; G := PalG[I]; B := PalB[I];
      L := R + G + B;
      Diff := L - TargetL;
      if Diff < 0 then Diff := -Diff;
      Mn := R; if G < Mn then Mn := G; if B < Mn then Mn := B;
      Mx := R; if G > Mx then Mx := G; if B > Mx then Mx := B;
      Sat := Mx - Mn;
      Score := Diff + Sat;
      if Score < BestScore then
      begin
        BestScore := Score;
        NewMid := I;
      end;
    end;
  UpdateUiColors := (NewBg <> UiBg) or (NewMid <> UiMid) or (NewFg <> UiFg);
  UiBg := NewBg;
  UiMid := NewMid;
  UiFg := NewFg;
end;

procedure ApplyPalette;
var
  I, MinL, MaxL: Integer;
begin
  if DirectColor then
  begin
    for I := 0 to 15 do
      DispCol[I] := RGBToColor(PalR[I], PalG[I], PalB[I]);
    Exit;
  end;
  if PalDepth > 0 then
  begin
    for I := 0 to 15 do
      SetRGBPalette(I, PalR[I], PalG[I], PalB[I]);
  end;
  UpdateUiColors;
  if (not IsolatedUi) and (PalDepth > 0) then
  begin
    MinL := Integer(PalR[UiBg]) + Integer(PalG[UiBg]) + Integer(PalB[UiBg]);
    MaxL := Integer(PalR[UiFg]) + Integer(PalG[UiFg]) + Integer(PalB[UiFg]);
    if MaxL - MinL < 180 then
    begin
      if MinL > 380 then
        SetRGBPalette(UiBg, 0, 0, 0)
      else
        SetRGBPalette(UiFg, 255, 255, 255);
    end;
  end;
end;

function ClosestPalColor(R, G, B: Integer): Byte;
var
  I, DR, DG, DB, Dist, BestDist, BestI: Integer;
begin
  BestI := 0;
  BestDist := 32767;
  for I := 0 to 15 do
  begin
    DR := R - Integer(PalR[I]); if DR < 0 then DR := -DR;
    DG := G - Integer(PalG[I]); if DG < 0 then DG := -DG;
    DB := B - Integer(PalB[I]); if DB < 0 then DB := -DB;
    Dist := DR + DG + DB;
    if Dist < BestDist then
    begin
      BestDist := Dist;
      BestI := I;
    end;
  end;
  ClosestPalColor := Byte(BestI);
end;

procedure SpecGetRGB(Idx: Integer; var R, G, B: Integer);
var
  V: Integer;
begin
  if (Idx and 8) <> 0 then V := 255 else V := 205;
  if (Idx and 2) <> 0 then R := V else R := 0;
  if (Idx and 4) <> 0 then G := V else G := 0;
  if (Idx and 1) <> 0 then B := V else B := 0;
end;

function SpecMatchRGB(R, G, B: Integer): Integer;
var
  I, SR, SG, SB, DR, DG, DB, Dist, BestDist, BestI: Integer;
begin
  BestI := 0;
  BestDist := 32767;
  for I := 0 to 15 do
  begin
    SpecGetRGB(I, SR, SG, SB);
    DR := R - SR; if DR < 0 then DR := -DR;
    DG := G - SG; if DG < 0 then DG := -DG;
    DB := B - SB; if DB < 0 then DB := -DB;
    Dist := DR + DG + DB;
    if Dist < BestDist then
    begin
      BestDist := Dist;
      BestI := I;
    end;
  end;
  SpecMatchRGB := BestI;
end;

function C64MatchRGB(R, G, B: Integer): Integer;
var
  I, DR, DG, DB, Dist, BestDist, BestI: Integer;
begin
  BestI := 0;
  BestDist := 32767;
  for I := 0 to 15 do
  begin
    DR := R - Integer(C64PalR[I]); if DR < 0 then DR := -DR;
    DG := G - Integer(C64PalG[I]); if DG < 0 then DG := -DG;
    DB := B - Integer(C64PalB[I]); if DB < 0 then DB := -DB;
    Dist := DR + DG + DB;
    if Dist < BestDist then
    begin
      BestDist := Dist;
      BestI := I;
    end;
  end;
  C64MatchRGB := BestI;
end;

function C64RgbDist(C1, C2: Integer): Integer;
var
  DR, DG, DB: Integer;
begin
  DR := Integer(C64PalR[C1 and 15]) - Integer(C64PalR[C2 and 15]); if DR < 0 then DR := -DR;
  DG := Integer(C64PalG[C1 and 15]) - Integer(C64PalG[C2 and 15]); if DG < 0 then DG := -DG;
  DB := Integer(C64PalB[C1 and 15]) - Integer(C64PalB[C2 and 15]); if DB < 0 then DB := -DB;
  C64RgbDist := DR + DG + DB;
end;

function C64NearLow8(C: Integer): Integer;
var
  I, D, BestD, BestI: Integer;
begin
  C := C and 15;
  if C < 8 then begin C64NearLow8 := C; Exit; end;
  BestI := 0;
  BestD := 32767;
  for I := 0 to 7 do
  begin
    D := C64RgbDist(C, I);
    if D < BestD then begin BestD := D; BestI := I; end;
  end;
  C64NearLow8 := BestI;
end;

function SpecRgbDist(C1, C2: Integer): Integer;
var
  R1, G1, B1, R2, G2, B2, DR, DG, DB: Integer;
begin
  SpecGetRGB(C1, R1, G1, B1);
  SpecGetRGB(C2, R2, G2, B2);
  DR := R1 - R2; if DR < 0 then DR := -DR;
  DG := G1 - G2; if DG < 0 then DG := -DG;
  DB := B1 - B2; if DB < 0 then DB := -DB;
  SpecRgbDist := DR + DG + DB;
end;

procedure UpdateTargetPreviewCols;
var
  I, R, G, B: Integer;
begin
  if HaveTargetPal then Exit;
  for I := 0 to 15 do
  begin
    C64DispCol[I] := DispCol[ClosestPalColor(C64PalR[I], C64PalG[I], C64PalB[I])];
    SpecGetRGB(I, R, G, B);
    SpecDispCol[I] := DispCol[ClosestPalColor(R, G, B)];
  end;
end;

procedure InitPalette;
var
  I, R, G, B: Integer;
begin
  PalDepth := GetPaletteDepth;
  DirectColor := (PalDepth = 0) and (GetMaxColor > 15);
  CanEditPal := (PalDepth > 0) or DirectColor;
  IsolatedUi := ((GetMaxColor >= 18) and (PalDepth > 0)) or DirectColor;
  HaveTargetPal := DirectColor or (IsolatedUi and (GetMaxColor >= 63));
  if DirectColor then
  begin
    for I := 0 to 15 do
    begin
      PalR[I] := DefPalR[I];
      PalG[I] := DefPalG[I];
      PalB[I] := DefPalB[I];
      DispCol[I] := RGBToColor(PalR[I], PalG[I], PalB[I]);
      C64DispCol[I] := RGBToColor(C64PalR[I], C64PalG[I], C64PalB[I]);
      SpecGetRGB(I, R, G, B);
      SpecDispCol[I] := RGBToColor(R, G, B);
    end;
    UiBg := RGBToColor(0, 0, 0);
    UiMid := RGBToColor(120, 120, 120);
    UiFg := RGBToColor(255, 255, 255);
  end
  else if IsolatedUi then
  begin
    for I := 0 to 15 do
    begin
      SetRGBPalette(I, DefPalR[I], DefPalG[I], DefPalB[I]);
      GetRGBPalette(I, R, G, B);
      PalR[I] := Byte(R);
      PalG[I] := Byte(G);
      PalB[I] := Byte(B);
      DispCol[I] := I;
    end;
    UiBg := 16;
    UiMid := 17;
    UiFg := 18;
    SetRGBPalette(UiBg, 0, 0, 0);
    SetRGBPalette(UiMid, 120, 120, 120);
    SetRGBPalette(UiFg, 255, 255, 255);
    if HaveTargetPal then
    begin
      for I := 0 to 15 do
      begin
        SetRGBPalette(32 + I, C64PalR[I], C64PalG[I], C64PalB[I]);
        C64DispCol[I] := 32 + I;
        SpecGetRGB(I, R, G, B);
        SetRGBPalette(48 + I, R, G, B);
        SpecDispCol[I] := 48 + I;
      end;
    end
    else
      UpdateTargetPreviewCols;
  end
  else
  begin
    for I := 0 to 15 do
    begin
      GetRGBPalette(I, R, G, B);
      PalR[I] := Byte(R);
      PalG[I] := Byte(G);
      PalB[I] := Byte(B);
      DispCol[I] := I;
    end;
    UiBg := -1;
    UiMid := -1;
    UiFg := -1;
    UpdateUiColors;
    UpdateTargetPreviewCols;
  end;
end;

function ContrastDot(Col: Integer): Integer;
begin
  if Integer(PalR[Col and 15]) + Integer(PalG[Col and 15]) +
     Integer(PalB[Col and 15]) < 300 then
    ContrastDot := UiFg
  else
    ContrastDot := UiBg;
end;

function LoadTga(Name: String): Boolean;
var
  F: file of Byte;
  SrcPal: array[0..767] of Byte;
  CMap: array[0..255] of Byte;
  Freq: array[0..255] of Integer;
  I, CMapLen, W, FH, NF, H, FBytes, TotalPx: Integer;
  FileLen, HdrSize, Pos, PxCnt, Cnt: Integer;
  UsedCnt, Slot, BestIdx, BestCnt: Integer;
  B, Err: Byte;
begin
  LoadTga := False;
  {$I-}
  Assign(F, Name);
  Reset(F);
  Err := IOResult;
  {$I+}
  if Err <> 0 then Exit;

  FileLen := 0;
  {$I-}
  while not Eof(F) do
  begin
    if FileLen >= MaxTgaBytes then
    begin
      Close(F);
      Err := IOResult;
      StatusMsg := 'TGA file too large';
      Exit;
    end;
    Read(F, B);
    TempBuf[FileLen] := B;
    Inc(FileLen);
  end;
  Close(F);
  Err := IOResult;
  {$I+}
  if (Err <> 0) or (FileLen < 18) then Exit;

  if not TgaOpen(TempBuf) then
  begin
    StatusMsg := 'Need 8-bit indexed TGA';
    Exit;
  end;

  W := TgaWidth;
  FH := TgaHeight;
  NF := TgaFrames;
  H := FH * NF;
  CMapLen := TgaColors;

  if (W < 1) or (W > MaxDim) or (H < 1) or (H > (MaxPixels div W)) then
  begin
    StatusMsg := 'Unsupported TGA size';
    Exit;
  end;

  TotalPx := W * H;
  HdrSize := 18 + Integer(TempBuf[0]) + CMapLen * (TempBuf[7] div 8);
  if FileLen < HdrSize then
  begin
    StatusMsg := 'Truncated TGA';
    Exit;
  end;
  if TempBuf[2] = 1 then
  begin
    if FileLen < HdrSize + TotalPx then
    begin
      StatusMsg := 'Truncated TGA';
      Exit;
    end;
  end
  else
  begin
    Pos := HdrSize;
    PxCnt := 0;
    while (Pos < FileLen) and (PxCnt < TotalPx) do
    begin
      B := TempBuf[Pos];
      Inc(Pos);
      Cnt := (B and 127) + 1;
      if (B and 128) <> 0 then
        Inc(Pos)
      else
        Inc(Pos, Cnt);
      Inc(PxCnt, Cnt);
    end;
    if (Pos > FileLen) or (PxCnt < TotalPx) then
    begin
      StatusMsg := 'Truncated TGA';
      Exit;
    end;
  end;

  TgaPal(SrcPal);
  ClearAllPixels;
  FBytes := W * FH;
  for I := 0 to NF - 1 do
    if not TgaNext(Pixels[I * FBytes]) then Break;
  for I := 0 to TotalPx - 1 do
    if Pixels[I] >= CMapLen then Pixels[I] := 0;

  FrameW := W;
  FrameH := FH;
  NumFrames := NF;
  TransCol := TgaTrans;

  if CanEditPal then
  begin
    if CMapLen <= 16 then
    begin
      for I := 0 to CMapLen - 1 do
      begin
        PalR[I] := SrcPal[I * 3];
        PalG[I] := SrcPal[I * 3 + 1];
        PalB[I] := SrcPal[I * 3 + 2];
      end;
      ApplyPalette;
    end
    else
    begin
      for I := 0 to CMapLen - 1 do Freq[I] := 0;
      for I := 0 to TotalPx - 1 do
        Inc(Freq[Pixels[I]]);
      if (TransCol >= 0) and (TransCol < CMapLen) and (Freq[TransCol] = 0) then
        Freq[TransCol] := 1;
      UsedCnt := 0;
      for I := 0 to CMapLen - 1 do
        if Freq[I] > 0 then Inc(UsedCnt);
      if UsedCnt <= 16 then
      begin
        Slot := 0;
        for I := 0 to CMapLen - 1 do
          if Freq[I] > 0 then
          begin
            CMap[I] := Byte(Slot);
            PalR[Slot] := SrcPal[I * 3];
            PalG[Slot] := SrcPal[I * 3 + 1];
            PalB[Slot] := SrcPal[I * 3 + 2];
            Inc(Slot);
          end
          else
            CMap[I] := 0;
        ApplyPalette;
      end
      else
      begin
        Slot := 0;
        if (TransCol >= 0) and (TransCol < CMapLen) then
        begin
          PalR[0] := SrcPal[TransCol * 3];
          PalG[0] := SrcPal[TransCol * 3 + 1];
          PalB[0] := SrcPal[TransCol * 3 + 2];
          Freq[TransCol] := -1;
          Slot := 1;
        end;
        while Slot < 16 do
        begin
          BestIdx := -1;
          BestCnt := 0;
          for I := 0 to CMapLen - 1 do
            if Freq[I] > BestCnt then
            begin
              BestCnt := Freq[I];
              BestIdx := I;
            end;
          if BestIdx < 0 then Break;
          PalR[Slot] := SrcPal[BestIdx * 3];
          PalG[Slot] := SrcPal[BestIdx * 3 + 1];
          PalB[Slot] := SrcPal[BestIdx * 3 + 2];
          Freq[BestIdx] := -1;
          Inc(Slot);
        end;
        ApplyPalette;
        for I := 0 to CMapLen - 1 do
          CMap[I] := ClosestPalColor(SrcPal[I * 3], SrcPal[I * 3 + 1], SrcPal[I * 3 + 2]);
        if (TransCol >= 0) and (TransCol < CMapLen) then
          CMap[TransCol] := 0;
        StatusMsg := 'Reduced to 16 colors';
      end;
      Pix8Remap(Pixels, TotalPx, CMap);
      if (TransCol >= 0) and (TransCol < CMapLen) then
        TransCol := CMap[TransCol];
    end;
  end
  else
  begin
    for I := 0 to CMapLen - 1 do
      CMap[I] := ClosestPalColor(SrcPal[I * 3], SrcPal[I * 3 + 1], SrcPal[I * 3 + 2]);
    Pix8Remap(Pixels, TotalPx, CMap);
    if (TransCol >= 0) and (TransCol < CMapLen) then
      TransCol := CMap[TransCol];
  end;

  if (TransCol >= 16) then TransCol := -1;
  UpdateTargetPreviewCols;
  CurFrame := 0;
  CurX := 0;
  CurY := 0;
  Dirty := False;
  LoadTga := True;
end;

function EncodeTgaRle(TotalH: Integer): Integer;
var
  Row, X, Base, Run, RawStart, RawLen, OutLen, MaxOut: Integer;
  C: Byte;
begin
  MaxOut := FrameW * TotalH;
  OutLen := 0;
  for Row := 0 to TotalH - 1 do
  begin
    Base := Row * FrameW;
    X := 0;
    while X < FrameW do
    begin
      C := Pixels[Base + X];
      Run := 1;
      while (X + Run < FrameW) and (Run < 128) and
            (Pixels[Base + X + Run] = C) do
        Inc(Run);
      if Run >= 3 then
      begin
        if OutLen + 2 >= MaxOut then begin EncodeTgaRle := MaxOut; Exit; end;
        TempBuf[OutLen] := Byte($80 or (Run - 1));
        TempBuf[OutLen + 1] := C;
        Inc(OutLen, 2);
        Inc(X, Run);
      end
      else
      begin
        RawStart := X;
        RawLen := 0;
        while (X < FrameW) and (RawLen < 128) do
        begin
          if (X + 2 < FrameW) and (Pixels[Base + X] = Pixels[Base + X + 1]) and
             (Pixels[Base + X] = Pixels[Base + X + 2]) then
            Break;
          Inc(X);
          Inc(RawLen);
        end;
        if OutLen + 1 + RawLen >= MaxOut then begin EncodeTgaRle := MaxOut; Exit; end;
        TempBuf[OutLen] := Byte(RawLen - 1);
        Inc(OutLen);
        for Run := 0 to RawLen - 1 do
        begin
          TempBuf[OutLen] := Pixels[Base + RawStart + Run];
          Inc(OutLen);
        end;
      end;
    end;
  end;
  EncodeTgaRle := OutLen;
end;

function SaveTga(Name: String): Boolean;
var
  F: file of Byte;
  Hdr: array[0..17] of Byte;
  I, TotalH, TotalPx, RleLen: Integer;
  B, Err: Byte;
begin
  SaveTga := False;
  if Name = '' then Exit;

  for I := 0 to 17 do Hdr[I] := 0;
  TotalH := FrameH * NumFrames;
  TotalPx := FrameW * TotalH;
  RleLen := EncodeTgaRle(TotalH);

  if TransCol >= 0 then
    Hdr[0] := 7
  else if NumFrames > 1 then
    Hdr[0] := 6;
  Hdr[1] := 1;            { ColorMapType = 1 }
  if RleLen < TotalPx then
    Hdr[2] := 9           { ImageType = RLE color-mapped }
  else
    Hdr[2] := 1;          { ImageType = uncompressed color-mapped }
  Hdr[5] := 16;           { CMapLength = 16 }
  Hdr[7] := 24;           { CMapDepth = 24-bit BGR }
  Hdr[12] := FrameW and 255;
  Hdr[13] := FrameW shr 8;
  Hdr[14] := TotalH and 255;
  Hdr[15] := TotalH shr 8;
  Hdr[16] := 8;           { PixelDepth = 8 }
  Hdr[17] := $20;         { Top-to-bottom origin }

  {$I-}
  Assign(F, Name);
  Rewrite(F);
  Err := IOResult;
  {$I+}
  if Err <> 0 then Exit;

  {$I-}
  for I := 0 to 17 do
    Write(F, Hdr[I]);
  if (NumFrames > 1) or (TransCol >= 0) then
  begin
    B := Ord('T'); Write(F, B);
    B := Ord('E'); Write(F, B);
    B := Ord('L'); Write(F, B);
    B := Ord('A'); Write(F, B);
    B := NumFrames and 255; Write(F, B);
    B := NumFrames shr 8; Write(F, B);
    if TransCol >= 0 then
    begin
      B := Byte(TransCol);
      Write(F, B);
    end;
  end;
  for I := 0 to 15 do
  begin
    B := PalB[I]; Write(F, B);
    B := PalG[I]; Write(F, B);
    B := PalR[I]; Write(F, B);
  end;
  if RleLen < TotalPx then
  begin
    for I := 0 to RleLen - 1 do
      Write(F, TempBuf[I]);
  end
  else
  begin
    for I := 0 to TotalPx - 1 do
      Write(F, Pixels[I]);
  end;
  Close(F);
  Err := IOResult;
  {$I+}

  if Err = 0 then
  begin
    Dirty := False;
    UndoWasDirty := True;
    SaveTga := True;
  end;
end;

procedure ComputeLayout;
var
  MaxGridW, MaxGridH, CellW, CellH, RightX: Integer;
begin
  ScrW := GetMaxX + 1;
  ScrH := GetMaxY + 1;
  MaxGridH := ScrH - 16;
  MaxGridW := ScrW - 108;
  CellW := MaxGridW div FrameW;
  CellH := MaxGridH div FrameH;
  if CellW < CellH then CellSize := CellW else CellSize := CellH;
  if CellSize > 16 then CellSize := 16;
  if CellSize < 2 then CellSize := 2;

  GridX := 2;
  if MaxGridW > FrameW * CellSize then
    GridX := 2 + (MaxGridW - FrameW * CellSize) div 2;
  GridY := 2;
  if MaxGridH > FrameH * CellSize then
    GridY := 2 + (MaxGridH - FrameH * CellSize) div 2;
  RightX := ((ScrW - 104) div 8) * 8;

  PalX := RightX;
  PalCell := 12;
  PalY := 2;
  PrevX := RightX + 56;
  PrevY := 2;
  ShowPreview := (FrameW <= 32) and (FrameH <= 32);
  ShowC64 := (FrameW <= 24) and (FrameH <= 21);
  ShowSpec := (FrameW = 8) and (FrameH = 8);
  if ShowC64 and (FrameH > 18) then
    PrevPad := 1
  else
    PrevPad := 2;
  StatusY := 56;
  BtnX := RightX;
  BtnY := 68;
end;

procedure DrawGridCell(X, Y: Integer);
var
  Px, Py, Col, ScreenCol, DotCol: Integer;
begin
  Col := Pixels[CurFrame * FrameBytes + Y * FrameW + X];
  ScreenCol := DispCol[Col and 15];
  Px := GridX + X * CellSize;
  Py := GridY + Y * CellSize;
  if CellSize > 3 then
  begin
    FillBox(Px + 1, Py + 1, CellSize - 1, CellSize - 1, ScreenCol);
    SetColor(UiMid);
    Line(Px, Py, Px + CellSize - 1, Py);
    Line(Px, Py, Px, Py + CellSize - 1);
  end
  else
    FillBox(Px, Py, CellSize, CellSize, ScreenCol);
  if (TransCol >= 0) and (Col = TransCol) then
  begin
    DotCol := ContrastDot(Col);
    if CellSize > 3 then
      PutPixel(Px + CellSize div 2, Py + CellSize div 2, DotCol)
    else
      PutPixel(Px, Py, DotCol);
  end;
end;

procedure DrawCursorBox(Show: Boolean);
var
  Px, Py, Col: Integer;
begin
  Px := GridX + CurX * CellSize;
  Py := GridY + CurY * CellSize;
  if Show and (not PalFocus) and (not EditingColor) then
    Col := UiFg
  else if CellSize > 3 then
    Col := UiMid
  else
    Col := DispCol[Pixels[CurFrame * FrameBytes + CurY * FrameW + CurX] and 15];
  DrawRect(Px, Py, CellSize + 1, CellSize + 1, Col);
end;

procedure DrawC64SpritePreview(FrameIdx, PX, PY: Integer);
var
  Base, X, Y, I, TransIdx, Col, BgVic, BgDisp, NUsed, Cnt, BestD, BestJ, D, C2: Integer;
  CL, CR, Code: Integer;
  VicPal: array[0..15] of Byte;
  Used: array[0..15] of Byte;
  Pal3: array[0..2] of Byte;
  SlotOf: array[0..15] of Byte;
begin
  for I := 0 to 15 do
  begin
    VicPal[I] := Byte(C64MatchRGB(PalR[I], PalG[I], PalB[I]));
    Used[I] := 0;
    SlotOf[I] := 0;
  end;
  if TransCol >= 0 then TransIdx := TransCol else TransIdx := 0;
  BgVic := VicPal[BgColor and 15];
  BgDisp := C64DispCol[BgVic];
  FillBox(PX, PY, FrameW + PrevPad * 2, FrameH + PrevPad * 2, BgDisp);

  Base := FrameIdx * FrameBytes;
  for I := 0 to FrameBytes - 1 do
  begin
    Col := Pixels[Base + I] and 15;
    if Col <> TransIdx then
      Used[Col] := 1;
  end;

  { Pick up to 3 used non-transparent palette slots in ascending index order (1 > 2 > ... > 15) }
  Cnt := 0;
  NUsed := 0;
  for I := 0 to 15 do
    if Used[I] <> 0 then
    begin
      Inc(NUsed);
      if Cnt < 3 then
      begin
        Pal3[Cnt] := VicPal[I];
        Inc(Cnt);
      end;
    end;

  if NUsed <= 1 then
  begin
    for Y := 0 to FrameH - 1 do
      for X := 0 to FrameW - 1 do
      begin
        Col := Pixels[Base + Y * FrameW + X] and 15;
        if Col <> TransIdx then
          PutPixel(PX + PrevPad + X, PY + PrevPad + Y, C64DispCol[VicPal[Col]]);
      end;
    Exit;
  end;

  { Map every non-transparent palette index to sprite slot 1..Cnt (lower slot = higher priority) }
  for I := 0 to 15 do
    if Used[I] <> 0 then
    begin
      BestJ := 0;
      BestD := 32767;
      for C2 := 0 to Cnt - 1 do
      begin
        D := C64RgbDist(VicPal[I], Pal3[C2]);
        if D < BestD then
        begin
          BestD := D;
          BestJ := C2;
        end;
      end;
      SlotOf[I] := Byte(BestJ + 1);
    end;

  { Multicolor 2:1 horizontal pairs: higher logical slot wins (3 > 2 > 1 > 0), symmetric }
  for Y := 0 to FrameH - 1 do
  begin
    X := 0;
    while X < FrameW do
    begin
      CL := SlotOf[Pixels[Base + Y * FrameW + X] and 15];
      if X + 1 < FrameW then
        CR := SlotOf[Pixels[Base + Y * FrameW + X + 1] and 15]
      else
        CR := 0;
      if CL >= CR then Code := CL else Code := CR;
      if Code <> 0 then
      begin
        PutPixel(PX + PrevPad + X, PY + PrevPad + Y, C64DispCol[Pal3[Code - 1]]);
        if X + 1 < FrameW then
          PutPixel(PX + PrevPad + X + 1, PY + PrevPad + Y, C64DispCol[Pal3[Code - 1]]);
      end;
      Inc(X, 2);
    end;
  end;
end;

procedure DrawC64TilePreview(FrameIdx, PX, PY: Integer);
var
  Base, X, Y, I, TBg, TC1, TC2, HiresFg, Acc, BestCnt, N, V: Integer;
  BCode, BDist, D, Code, CLeft, CRight: Integer;
  HiresOk: Boolean;
  TPal: array[0..15] of Byte;
  TilePx: array[0..63] of Byte;
  Cnt: array[0..15] of Byte;
  CMap: array[0..15] of Byte;
  SlotCol: array[0..3] of Byte;
begin
  for I := 0 to 15 do
  begin
    TPal[I] := Byte(C64MatchRGB(PalR[I], PalG[I], PalB[I]));
    Cnt[I] := 0;
  end;
  TBg := TPal[0];
  TC1 := TPal[1];
  TC2 := TPal[2];
  FillBox(PX, PY, 8 + PrevPad * 2, 8 + PrevPad * 2, C64DispCol[TBg]);

  Base := FrameIdx * FrameBytes;
  for I := 0 to 63 do
  begin
    N := TPal[Pixels[Base + I] and 15];
    TilePx[I] := Byte(N);
    Inc(Cnt[N]);
  end;

  HiresOk := True;
  HiresFg := -1;
  for I := 0 to 15 do
    if (Cnt[I] > 0) and (I <> TBg) then
    begin
      if I >= 8 then
        HiresOk := False
      else if HiresFg < 0 then
        HiresFg := I
      else
        HiresOk := False;
    end;
  if HiresOk then
  begin
    if HiresFg < 0 then HiresFg := 0;
    for Y := 0 to 7 do
      for X := 0 to 7 do
        if TilePx[Y * 8 + X] <> TBg then
          PutPixel(PX + PrevPad + X, PY + PrevPad + Y, C64DispCol[HiresFg]);
    Exit;
  end;

  { Pick dominant non-shared low-8 accent, breaking ties toward lower palette index }
  Acc := 0;
  BestCnt := 0;
  for I := 3 to 15 do
  begin
    V := TPal[I];
    if (V < 8) and (V <> TBg) and (V <> TC1) and (V <> TC2) and (Cnt[V] > BestCnt) then
    begin
      BestCnt := Cnt[V];
      Acc := V;
    end;
  end;
  if BestCnt = 0 then
    for I := 3 to 15 do
    begin
      V := TPal[I];
      if (V >= 8) and (V <> TBg) and (V <> TC1) and (V <> TC2) and (Cnt[V] > BestCnt) then
      begin
        BestCnt := Cnt[V];
        Acc := C64NearLow8(V);
      end;
    end;

  SlotCol[0] := Byte(TBg);
  SlotCol[1] := Byte(TC1);
  SlotCol[2] := Byte(TC2);
  SlotCol[3] := Byte(Acc);
  for I := 0 to 15 do
  begin
    if Cnt[I] > 0 then
    begin
      if I = TBg then CMap[I] := 0
      else if I = TC1 then CMap[I] := 1
      else if I = TC2 then CMap[I] := 2
      else if I = Acc then CMap[I] := 3
      else
      begin
        BCode := 0;
        BDist := C64RgbDist(I, TBg);
        D := C64RgbDist(I, TC1);
        if D < BDist then begin BDist := D; BCode := 1; end;
        D := C64RgbDist(I, TC2);
        if D < BDist then begin BDist := D; BCode := 2; end;
        D := C64RgbDist(I, Acc);
        if D < BDist then BCode := 3;
        CMap[I] := Byte(BCode);
      end;
    end
    else
      CMap[I] := 0;
  end;

  { Multicolor 2:1 horizontal pairs: higher code wins (3 accent > 2 > 1 > 0 bg), symmetric }
  for Y := 0 to 7 do
  begin
    X := 0;
    while X < 8 do
    begin
      CLeft := CMap[TilePx[Y * 8 + X]];
      CRight := CMap[TilePx[Y * 8 + X + 1]];
      if CLeft >= CRight then Code := CLeft else Code := CRight;
      PutPixel(PX + PrevPad + X, PY + PrevPad + Y, C64DispCol[SlotCol[Code]]);
      PutPixel(PX + PrevPad + X + 1, PY + PrevPad + Y, C64DispCol[SlotCol[Code]]);
      Inc(X, 2);
    end;
  end;
end;

procedure DrawSpecTilePreview(FrameIdx, PX, PY: Integer);
var
  Base, X, Y, I, C0, N0, C1, N1, N, V, Bg, Paper, Ink, Br, EP, EI: Integer;
  TPal: array[0..15] of Byte;
  TilePx: array[0..63] of Byte;
  Cnt: array[0..15] of Byte;
  BMap: array[0..15] of Byte;
begin
  for I := 0 to 15 do
  begin
    TPal[I] := Byte(SpecMatchRGB(PalR[I], PalG[I], PalB[I]));
    Cnt[I] := 0;
    BMap[I] := 0;
  end;
  Base := FrameIdx * FrameBytes;
  for I := 0 to 63 do
  begin
    N := TPal[Pixels[Base + I] and 15];
    TilePx[I] := Byte(N);
    Inc(Cnt[N]);
  end;

  { Pick two dominant distinct 3-bit hues, breaking ties toward lower palette index }
  C0 := TPal[0]; N0 := 0;
  for I := 0 to 15 do
  begin
    V := TPal[I];
    if Cnt[V] > N0 then begin N0 := Cnt[V]; C0 := V; end;
  end;

  C1 := -1; N1 := 0;
  for I := 0 to 15 do
  begin
    V := TPal[I];
    if ((V and 7) <> (C0 and 7)) and (Cnt[V] > N1) then
    begin
      N1 := Cnt[V];
      C1 := V;
    end;
  end;

  if C1 < 0 then
  begin
    FillBox(PX, PY, 8 + PrevPad * 2, 8 + PrevPad * 2, SpecDispCol[C0]);
    Exit;
  end;

  Bg := TPal[0];
  if ((C1 and 7) = (Bg and 7)) and ((C0 and 7) <> (Bg and 7)) then
  begin
    Paper := C1;
    Ink := C0;
  end
  else
  begin
    Paper := C0;
    Ink := C1;
  end;

  if (Paper and 7) = 0 then
    Br := Ord(Ink >= 8)
  else if (Ink and 7) = 0 then
    Br := Ord(Paper >= 8)
  else
    Br := Ord(C0 >= 8);

  EP := Paper and 7;
  if (EP <> 0) and (Br <> 0) then EP := EP or 8;
  EI := Ink and 7;
  if (EI <> 0) and (Br <> 0) then EI := EI or 8;

  for I := 0 to 15 do
    if Cnt[I] > 0 then
    begin
      if I = EP then BMap[I] := 0
      else if I = EI then BMap[I] := 1
      else if SpecRgbDist(I, EI) < SpecRgbDist(I, EP) then BMap[I] := 1
      else BMap[I] := 0;
    end;

  FillBox(PX, PY, 8 + PrevPad * 2, 8 + PrevPad * 2, SpecDispCol[EP]);
  for Y := 0 to 7 do
    for X := 0 to 7 do
      if BMap[TilePx[Y * 8 + X]] <> 0 then
        PutPixel(PX + PrevPad + X, PY + PrevPad + Y, SpecDispCol[EI]);
end;

procedure DrawTargetPreviews(FrameIdx: Integer);
var
  CY, LblX, LblY: Integer;
begin
  if ShowSpec then
  begin
    SetColor(UiMid);
    OutTextXY(PrevX + 14, PrevY + 2, 'Ori');
    if TransCol >= 0 then
      DrawC64SpritePreview(FrameIdx, PrevX, PrevY + 16)
    else
      DrawC64TilePreview(FrameIdx, PrevX, PrevY + 16);
    SetColor(UiMid);
    OutTextXY(PrevX + 14, PrevY + 18, 'C64');
    DrawSpecTilePreview(FrameIdx, PrevX, PrevY + 32);
    SetColor(UiMid);
    OutTextXY(PrevX + 14, PrevY + 34, 'ZX');
  end
  else if ShowC64 then
  begin
    CY := PrevY + FrameH + PrevPad * 2 + 2;
    DrawC64SpritePreview(FrameIdx, PrevX, CY);
    LblX := PrevX + FrameW + PrevPad * 2 + 2;
    LblY := CY + PrevPad + (FrameH - 8) div 2;
    if LblY < CY then LblY := CY;
    if LblX + 16 <= ScrW then
    begin
      SetColor(UiMid);
      OutTextXY(LblX, LblY, '64');
    end;
  end;
end;

procedure DrawPreview(FrameIdx: Integer);
var
  X, Y, Base, BgDisp: Integer;
begin
  BgDisp := DispCol[BgColor and 15];
  if not ShowPreview then
  begin
    FillBox(PrevX, PrevY, 36, 36, BgDisp);
    Exit;
  end;
  FillBox(PrevX, PrevY, FrameW + PrevPad * 2, FrameH + PrevPad * 2, BgDisp);
  Base := FrameIdx * FrameBytes;
  for Y := 0 to FrameH - 1 do
    for X := 0 to FrameW - 1 do
      PutPixel(PrevX + PrevPad + X, PrevY + PrevPad + Y,
               PreviewPixelCol(Pixels[Base + Y * FrameW + X]));
  DrawTargetPreviews(FrameIdx);
end;

procedure DrawPaletteSwatch(I: Integer);
var
  Col, Row, X, Y, DotCol: Integer;
begin
  Col := I and 3;
  Row := I shr 2;
  X := PalX + Col * PalCell;
  Y := PalY + Row * PalCell;
  FillBox(X + 1, Y + 1, PalCell - 2, PalCell - 2, DispCol[I]);
  if I = CurColor then
    DrawRect(X, Y, PalCell, PalCell, UiFg)
  else
    DrawRect(X, Y, PalCell, PalCell, UiMid);
  if (TransCol >= 0) and (I = TransCol) then
  begin
    DotCol := ContrastDot(I);
    FillBox(X + PalCell div 2 - 1, Y + PalCell div 2 - 1, 2, 2, DotCol);
  end;
end;

procedure DrawPalette;
var
  I: Integer;
begin
  if PalFocus then
    DrawRect(PalX - 2, PalY - 2, 4 * PalCell + 4, 4 * PalCell + 4, UiFg)
  else
    DrawRect(PalX - 2, PalY - 2, 4 * PalCell + 4, 4 * PalCell + 4, UiBg);
  for I := 0 to 15 do
    DrawPaletteSwatch(I);
end;

procedure RepaintColor(Idx: Integer);
var
  X, Y, Base, PF: Integer;
begin
  DrawPaletteSwatch(Idx);
  Base := CurFrame * FrameBytes;
  for Y := 0 to FrameH - 1 do
    for X := 0 to FrameW - 1 do
      if Pixels[Base + Y * FrameW + X] = Idx then
        DrawGridCell(X, Y);
  PF := CurFrame;
  if Playing then PF := PlayFrame;
  if Idx = BgColor then
    DrawPreview(PF)
  else if ShowPreview then
  begin
    Base := PF * FrameBytes;
    for Y := 0 to FrameH - 1 do
      for X := 0 to FrameW - 1 do
        if Pixels[Base + Y * FrameW + X] = Idx then
          PutPixel(PrevX + PrevPad + X, PrevY + PrevPad + Y, PreviewPixelCol(Idx));
    DrawTargetPreviews(PF);
  end;
end;

procedure DrawButtonOpt(X, Y, W: Integer; LabelText: String;
                        HotIdx: Integer; Centered, Active: Boolean);
var
  BX, BW, BgCol, TX, UX: Integer;
begin
  if Centered then
  begin
    BX := X;
    BW := W;
    TX := BX + (BW - Length(LabelText) * 8) div 2;
  end
  else
  begin
    BX := X - 2;
    BW := W + 2;
    TX := X;
  end;
  if Active then
    BgCol := UiFg
  else
    BgCol := UiMid;
  FillBox(BX, Y - 2, BW, 12, BgCol);
  SetColor(UiBg);
  OutTextXY(TX, Y, LabelText);
  if (HotIdx >= 1) and (HotIdx <= Length(LabelText)) then
  begin
    UX := TX + (HotIdx - 1) * 8;
    Line(UX, Y + 8, UX + 6, Y + 8);
  end;
end;

procedure DrawColorPanel;
var
  C, RY, Val: Integer;
  Lbl: String[1];
begin
  FillBox(BtnX - 2, BtnY - 2, 98, 12, UiBg);
  SetColor(UiFg);
  OutTextXY(BtnX, BtnY, 'RGB: #');
  DrawHexByte(BtnX + 48, BtnY, PalR[CurColor]);
  DrawHexByte(BtnX + 64, BtnY, PalG[CurColor]);
  DrawHexByte(BtnX + 80, BtnY, PalB[CurColor]);
  for C := 0 to 2 do
  begin
    RY := BtnY + 16 + C * 16;
    if C = 0 then begin Lbl := 'R'; Val := PalR[CurColor]; end
    else if C = 1 then begin Lbl := 'G'; Val := PalG[CurColor]; end
    else begin Lbl := 'B'; Val := PalB[CurColor]; end;
    if (C = EditCh) and (not PalFocus) then
    begin
      FillBox(BtnX - 2, RY - 2, 14, 12, UiFg);
      SetColor(UiBg);
    end
    else
    begin
      FillBox(BtnX - 2, RY - 2, 14, 12, UiBg);
      SetColor(UiFg);
    end;
    OutTextXY(BtnX + 1, RY, Lbl);
    DrawButtonOpt(BtnX + 14, RY, 20, '--', 0, True, Val > 0);
    DrawButtonOpt(BtnX + 36, RY, 18, '-',  0, True, Val > 0);
    DrawButtonOpt(BtnX + 56, RY, 18, '+',  0, True, Val < 255);
    DrawButtonOpt(BtnX + 76, RY, 20, '++', 0, True, Val < 255);
  end;
  DrawButtonOpt(BtnX - 2,  BtnY + 68, 48, 'Done', 1, True, True);
  DrawButtonOpt(BtnX + 48, BtnY + 68, 48, 'Undo', 1, True, UndoIdx >= 0);
end;

procedure DrawButtons;
var
  WS, HS: String[8];
  Multi: Boolean;
begin
  if EditingColor then
  begin
    DrawColorPanel;
    Exit;
  end;
  Str(FrameW, WS);
  Str(FrameH, HS);
  Multi := NumFrames > 1;
  DrawButtonOpt(BtnX - 2,  BtnY, 18, '<', 0, True, Multi);
  DrawButtonOpt(BtnX + 18, BtnY, 18, '>', 0, True, Multi);
  DrawButtonOpt(BtnX + 38, BtnY, 18, 'O', 0, True, Multi);
  DrawButtonOpt(BtnX + 58, BtnY, 18, '+', 0, True, NumFrames < MaxFrames);
  DrawButtonOpt(BtnX + 78, BtnY, 18, '-', 0, True, Multi);

  DrawButtonOpt(BtnX - 2,  BtnY + 16, 31, 'FlH', 3, True, True);
  DrawButtonOpt(BtnX + 31, BtnY + 16, 31, 'FlV', 3, True, True);
  DrawButtonOpt(BtnX + 64, BtnY + 16, 32, 'Rot', 1, True,
                (FrameW = FrameH) or ((NumFrames = 1) and (FrameW <= MaxFrameH) and (FrameH <= MaxDim)));

  DrawButtonOpt(BtnX, BtnY + 34, 96, 'Color', 1, False, CanEditPal);
  DrawButtonOpt(BtnX, BtnY + 50, 96, 'Transparent', 1, False, True);
  DrawButtonOpt(BtnX, BtnY + 66, 96, 'Size:' + WS + 'x' + HS, 3, False, True);
  DrawButtonOpt(BtnX, BtnY + 84, 96, 'Save', 1, False, True);
  DrawButtonOpt(BtnX, BtnY + 100, 96, 'Quit', 1, False, True);
end;

procedure DrawFrameLabel;
var
  S1, S2: String;
begin
  Str(CurFrame + 1, S1);
  Str(NumFrames, S2);
  FillBox(PalX + 56, StatusY, ScrW - PalX - 56, 8, UiBg);
  SetColor(UiFg);
  OutTextXY(PalX + 56, StatusY, S1 + '/' + S2);
end;

procedure DrawBottomBar;
var
  Title: String;
begin
  FillBox(0, ScrH - 10, ScrW, 10, UiBg);
  SetColor(UiFg);
  if StatusMsg <> '' then
    OutTextXY(0, ScrH - 10, StatusMsg)
  else
  begin
    if FileName = '' then
      Title := '[untitled]'
    else
      Title := FileName;
    if Dirty then Title := Title + '*';
    OutTextXY(0, ScrH - 10, 'File: ' + Title);
    Line(0, ScrH - 2, 6, ScrH - 2);
  end;
end;

procedure DrawFullFrame;
var
  X, Y: Integer;
begin
  for Y := 0 to FrameH - 1 do
    for X := 0 to FrameW - 1 do
      DrawGridCell(X, Y);
  DrawCursorBox(True);
  DrawPreview(CurFrame);
  DrawFrameLabel;
end;

procedure DiffPreview(OldF, NewF: Integer);
var
  X, Y, OldBase, NewBase, Off: Integer;
  NewCol: Byte;
begin
  if not ShowPreview then Exit;
  OldBase := OldF * FrameBytes;
  NewBase := NewF * FrameBytes;
  for Y := 0 to FrameH - 1 do
    for X := 0 to FrameW - 1 do
    begin
      Off := Y * FrameW + X;
      NewCol := Pixels[NewBase + Off];
      if Pixels[OldBase + Off] <> NewCol then
        PutPixel(PrevX + PrevPad + X, PrevY + PrevPad + Y, PreviewPixelCol(NewCol));
    end;
  DrawTargetPreviews(NewF);
end;

procedure SwitchFrameDiff(OldF, NewF: Integer);
var
  X, Y, OldBase, NewBase, Off: Integer;
  NewCol: Byte;
begin
  OldBase := OldF * FrameBytes;
  NewBase := NewF * FrameBytes;
  for Y := 0 to FrameH - 1 do
    for X := 0 to FrameW - 1 do
    begin
      Off := Y * FrameW + X;
      NewCol := Pixels[NewBase + Off];
      if Pixels[OldBase + Off] <> NewCol then
      begin
        DrawGridCell(X, Y);
        if (X = CurX) and (Y = CurY) then DrawCursorBox(True);
        if ShowPreview and (not Playing) then
          PutPixel(PrevX + PrevPad + X, PrevY + PrevPad + Y, PreviewPixelCol(NewCol));
      end;
    end;
  if ShowPreview and (not Playing) then
    DrawTargetPreviews(NewF);
  DrawFrameLabel;
end;

procedure RedrawAll;
begin
  TextBackground(UiBg);
  SetColor(UiFg);
  ClrScr;
  ComputeLayout;
  DrawFullFrame;
  DrawRect(GridX, GridY, FrameW * CellSize + 1, FrameH * CellSize + 1, UiMid);
  DrawPalette;
  DrawButtons;
  SetColor(UiFg);
  OutTextXY(PalX, StatusY, 'Frame: ');
  DrawFrameLabel;
  DrawBottomBar;
end;

procedure SetCell(X, Y, Col: Integer);
var
  Idx: Integer;
  WasDirty: Boolean;
begin
  Idx := CurFrame * FrameBytes + Y * FrameW + X;
  if Pixels[Idx] = Col then Exit;
  WasDirty := Dirty;
  Pixels[Idx] := Byte(Col);
  Dirty := True;
  UndoWasDirty := True;
  DrawGridCell(X, Y);
  if (X = CurX) and (Y = CurY) then DrawCursorBox(True);
  if ShowPreview and (not Playing) then
  begin
    PutPixel(PrevX + PrevPad + X, PrevY + PrevPad + Y, PreviewPixelCol(Col));
    DrawTargetPreviews(CurFrame);
  end;
  if not WasDirty then DrawBottomBar;
end;

procedure MoveCursor(NX, NY: Integer);
begin
  if NX < 0 then NX := 0;
  if NX >= FrameW then NX := FrameW - 1;
  if NY < 0 then NY := 0;
  if NY >= FrameH then NY := FrameH - 1;
  if (NX = CurX) and (NY = CurY) then Exit;
  DrawCursorBox(False);
  CurX := NX;
  CurY := NY;
  DrawCursorBox(True);
end;

function PromptText(Prompt: String; var ValStr: String): Boolean;
var
  Ch: Char;
  Buf: String;
  NeedDraw: Boolean;
begin
  Buf := ValStr;
  PromptText := False;
  NeedDraw := True;
  while True do
  begin
    if NeedDraw then
    begin
      FillBox(0, ScrH - 10, ScrW, 10, UiBg);
      SetColor(UiFg);
      OutTextXY(0, ScrH - 10, Prompt + Buf + '_');
      NeedDraw := False;
    end;
    if not KeyPressed then
    begin
      Delay(15);
      Continue;
    end;
    Ch := ReadKey;
    if Ch = #0 then
    begin
      if KeyPressed then ReadKey;
      Continue;
    end;
    if Ch = #27 then
    begin
      DrawBottomBar;
      Exit;
    end;
    if (Ch = #13) or (Ch = #10) then
    begin
      ValStr := Buf;
      PromptText := True;
      DrawBottomBar;
      Exit;
    end;
    if (Ch = #8) or (Ch = #127) then
    begin
      if Length(Buf) > 0 then
      begin
        SetLength(Buf, Length(Buf) - 1);
        NeedDraw := True;
      end;
    end
    else if (Ord(Ch) >= 32) and (Length(Buf) < 60) then
    begin
      Buf := Buf + Ch;
      NeedDraw := True;
    end;
  end;
end;

procedure DoSave(AskName: Boolean);
var
  NameBuf: String;
  I: Integer;
  HasDot: Boolean;
begin
  NameBuf := FileName;
  if AskName or (NameBuf = '') then
  begin
    if not PromptText('Save as: ', NameBuf) then Exit;
    if NameBuf = '' then Exit;
    HasDot := False;
    for I := Length(NameBuf) downto 1 do
    begin
      if (NameBuf[I] = '/') or (NameBuf[I] = '\') or (NameBuf[I] = ':') then Break;
      if NameBuf[I] = '.' then begin HasDot := True; Break; end;
    end;
    if (not HasDot) and (Length(NameBuf) <= 60) then
      NameBuf := NameBuf + '.tga';
    FileName := NameBuf;
  end;
  if SaveTga(FileName) then
    StatusMsg := 'Saved ' + FileName
  else
    StatusMsg := 'Save failed!';
  DrawBottomBar;
end;

procedure AddFrame;
var
  I, SrcOff, DstOff: Integer;
  WasDirty: Boolean;
begin
  if NumFrames >= MaxFrames then
  begin
    StatusMsg := 'Max frames reached';
    DrawBottomBar;
    Exit;
  end;
  SrcOff := CurFrame * FrameBytes;
  DstOff := NumFrames * FrameBytes;
  for I := 0 to FrameBytes - 1 do
    Pixels[DstOff + I] := Pixels[SrcOff + I];
  WasDirty := Dirty;
  CurFrame := NumFrames;
  Inc(NumFrames);
  Dirty := True;
  StatusMsg := '';
  DrawFrameLabel;
  DrawButtons;
  if not WasDirty then DrawBottomBar;
end;

procedure DeleteFrame;
var
  I, StartOff, TailBytes, X, Y, Off: Integer;
  NewCol: Byte;
  WasDirty: Boolean;
begin
  if NumFrames <= 1 then Exit;
  StartOff := CurFrame * FrameBytes;
  for I := 0 to FrameBytes - 1 do
    TempBuf[I] := Pixels[StartOff + I];
  TailBytes := (NumFrames - 1 - CurFrame) * FrameBytes;
  for I := 0 to TailBytes - 1 do
    Pixels[StartOff + I] := Pixels[StartOff + FrameBytes + I];
  WasDirty := Dirty;
  Dec(NumFrames);
  if NumFrames <= 1 then Playing := False;
  if CurFrame >= NumFrames then CurFrame := NumFrames - 1;
  Dirty := True;
  StatusMsg := '';
  StartOff := CurFrame * FrameBytes;
  for Y := 0 to FrameH - 1 do
    for X := 0 to FrameW - 1 do
    begin
      Off := Y * FrameW + X;
      NewCol := Pixels[StartOff + Off];
      if TempBuf[Off] <> NewCol then
      begin
        DrawGridCell(X, Y);
        if (X = CurX) and (Y = CurY) then DrawCursorBox(True);
        if ShowPreview and (not Playing) then
          PutPixel(PrevX + PrevPad + X, PrevY + PrevPad + Y, PreviewPixelCol(NewCol));
      end;
    end;
  if ShowPreview and (not Playing) then
    DrawTargetPreviews(CurFrame);
  DrawFrameLabel;
  DrawButtons;
  if not WasDirty then DrawBottomBar;
end;

procedure DoPrevFrame;
var
  OldF: Integer;
begin
  if NumFrames > 1 then
  begin
    OldF := CurFrame;
    CurFrame := (CurFrame + NumFrames - 1) mod NumFrames;
    SwitchFrameDiff(OldF, CurFrame);
  end;
end;

procedure DoNextFrame;
var
  OldF: Integer;
begin
  if NumFrames > 1 then
  begin
    OldF := CurFrame;
    CurFrame := (CurFrame + 1) mod NumFrames;
    SwitchFrameDiff(OldF, CurFrame);
  end;
end;

procedure TogglePlay;
var
  OldF: Integer;
begin
  if NumFrames <= 1 then Exit;
  OldF := PlayFrame;
  Playing := not Playing;
  PlayFrame := CurFrame;
  LastAnimMs := GetTickCount;
  if not Playing then DiffPreview(OldF, CurFrame);
end;

procedure ToggleTransp;
begin
  if TransCol = CurColor then
    TransCol := -1
  else
    TransCol := CurColor;
  DrawFullFrame;
  DrawPalette;
end;

procedure DoTransform(Mode: Integer);
var
  Tmp: Integer;
  WasDirty: Boolean;
begin
  if ((Mode and 1) <> 0) and (FrameW <> FrameH) then
  begin
    if (NumFrames = 1) and (FrameW <= MaxFrameH) and (FrameH <= MaxDim) then
    begin
      Pix8Transform(Pixels[0], FrameW, FrameH, Mode);
      Tmp := FrameW;
      FrameW := FrameH;
      FrameH := Tmp;
      if CurX >= FrameW then CurX := FrameW - 1;
      if CurY >= FrameH then CurY := FrameH - 1;
      Dirty := True;
      UndoWasDirty := True;
      StatusMsg := '';
      RedrawAll;
    end
    else
    begin
      StatusMsg := 'Need square frame';
      DrawBottomBar;
    end;
    Exit;
  end;
  Pix8Transform(Pixels[CurFrame * FrameBytes], FrameW, FrameH, Mode);
  WasDirty := Dirty;
  Dirty := True;
  UndoWasDirty := True;
  StatusMsg := '';
  DrawFullFrame;
  if not WasDirty then DrawBottomBar;
end;

procedure DoRoll(DX, DY: Integer);
var
  WasDirty: Boolean;
begin
  Pix8Roll(Pixels[CurFrame * FrameBytes], FrameW, FrameH, DX, DY);
  WasDirty := Dirty;
  Dirty := True;
  UndoWasDirty := True;
  StatusMsg := '';
  DrawFullFrame;
  if not WasDirty then DrawBottomBar;
end;

procedure SetBgColor(NewBg: Integer);
begin
  if NewBg = BgColor then Exit;
  BgColor := NewBg;
  DrawPreview(CurFrame);
end;

procedure DoQuit;
var
  Ch: Char;
begin
  if Dirty then
  begin
    FillBox(0, ScrH - 10, ScrW, 10, UiBg);
    SetColor(UiFg);
    OutTextXY(0, ScrH - 10, 'Discard unsaved changes (y/n)?');
    while not KeyPressed do Delay(15);
    Ch := ReadKey;
    if (Ch = 'y') or (Ch = 'Y') then
      Running := False
    else
      DrawBottomBar;
  end
  else
    Running := False;
end;

procedure ApplyResize(NW, NH: Integer);
var
  I, CW, CH, X, Y, Base: Integer;
  WasDirty: Boolean;
begin
  Base := CurFrame * FrameBytes;
  for I := 0 to NW * NH - 1 do TempBuf[I] := 0;
  CW := FrameW;
  if NW < CW then CW := NW;
  CH := FrameH;
  if NH < CH then CH := NH;
  for Y := 0 to CH - 1 do
    for X := 0 to CW - 1 do
      TempBuf[Y * NW + X] := Pixels[Base + Y * FrameW + X];

  FillBox(GridX, GridY, FrameW * CellSize + 1, FrameH * CellSize + 1, UiBg);
  FillBox(PrevX, PrevY, ScrW - PrevX, StatusY - PrevY, UiBg);

  ClearAllPixels;
  for I := 0 to NW * NH - 1 do
    Pixels[I] := TempBuf[I];
  WasDirty := Dirty;
  FrameW := NW;
  FrameH := NH;
  NumFrames := 1;
  CurFrame := 0;
  CurX := 0;
  CurY := 0;
  Playing := False;
  Dirty := True;
  StatusMsg := '';
  ComputeLayout;
  DrawFullFrame;
  DrawRect(GridX, GridY, FrameW * CellSize + 1, FrameH * CellSize + 1, UiMid);
  DrawButtons;
  if not WasDirty then DrawBottomBar;
end;

procedure DoResize;
var
  S, WS, HS: String;
  I, XPos, NW, NH, MH, C1, C2: Integer;
begin
  Str(FrameW, WS);
  Str(FrameH, HS);
  S := WS + 'x' + HS;
  if not PromptText('Size (WxH): ', S) then Exit;
  XPos := 0;
  for I := 1 to Length(S) do
    if (S[I] = 'x') or (S[I] = 'X') then
    begin
      XPos := I;
      Break;
    end;
  if XPos > 0 then
  begin
    WS := Copy(S, 1, XPos - 1);
    HS := Copy(S, XPos + 1, Length(S) - XPos);
    Val(WS, NW, C1);
    Val(HS, NH, C2);
  end
  else
  begin
    Val(S, NW, C1);
    NH := NW;
    C2 := C1;
  end;
  MH := MaxFrameH;
  if (C1 <> 0) or (C2 <> 0) or (NW < 1) or (NW > MaxDim) or
     (NH < 1) or (NH > MH) or (NW * NH > MaxPixels) then
  begin
    StatusMsg := 'Invalid size';
    DrawBottomBar;
    Exit;
  end;
  ApplyResize(NW, NH);
end;

function InBox(MX, MY, X, Y, W, H: Integer): Boolean;
begin
  InBox := (MX >= X) and (MX < X + W) and (MY >= Y) and (MY < Y + H);
end;

procedure SetPalFocus(On: Boolean);
begin
  if PalFocus = On then Exit;
  PalFocus := On;
  DrawCursorBox(not PalFocus);
  DrawPalette;
  if EditingColor then DrawColorPanel;
end;

procedure MovePalette(DX, DY: Integer);
var
  PC, PR, NewCol: Integer;
begin
  PC := (CurColor and 3) + DX;
  PR := (CurColor shr 2) + DY;
  if PC < 0 then PC := 0;
  if PC > 3 then PC := 3;
  if PR < 0 then PR := 0;
  if PR > 3 then PR := 3;
  NewCol := PR * 4 + PC;
  if NewCol <> CurColor then
  begin
    CurColor := NewCol;
    DrawPalette;
    if EditingColor then DrawColorPanel;
  end;
end;

procedure StartEditColor;
begin
  if not CanEditPal then Exit;
  UndoIdx := -1;
  EditCh := 0;
  PalFocus := False;
  EditingColor := True;
  DrawCursorBox(False);
  DrawPalette;
  FillBox(BtnX - 2, BtnY - 2, 98, 114, UiBg);
  DrawColorPanel;
end;

procedure EndEditColor;
begin
  if not EditingColor then Exit;
  EditingColor := False;
  PalFocus := False;
  DrawCursorBox(True);
  DrawPalette;
  FillBox(BtnX - 2, BtnY - 2, 98, 114, UiBg);
  DrawButtons;
end;

procedure UndoEditColor;
var
  Idx, OldDot, NewDisp: Integer;
  WasDirty, Switched, DispChanged: Boolean;
begin
  if UndoIdx < 0 then Exit;
  if not CanSetPalette(UndoIdx, UndoR, UndoG, UndoB) then Exit;
  Idx := UndoIdx;
  OldDot := ContrastDot(Idx);
  PalR[Idx] := Byte(UndoR);
  PalG[Idx] := Byte(UndoG);
  PalB[Idx] := Byte(UndoB);
  DispChanged := False;
  if DirectColor then
  begin
    NewDisp := RGBToColor(UndoR, UndoG, UndoB);
    if NewDisp <> DispCol[Idx] then
    begin
      DispCol[Idx] := NewDisp;
      DispChanged := True;
    end;
  end
  else
    SetRGBPalette(Idx, UndoR, UndoG, UndoB);
  UndoIdx := -1;
  WasDirty := Dirty;
  Dirty := UndoWasDirty;
  Switched := CurColor <> Idx;
  CurColor := Idx;
  if UpdateUiColors then
    RedrawAll
  else
  begin
    if Switched then DrawPalette;
    UpdateTargetPreviewCols;
    if DispChanged then
      RepaintColor(Idx)
    else if (Idx = TransCol) and (ContrastDot(Idx) <> OldDot) then
    begin
      DrawFullFrame;
      DrawPalette;
    end
    else if ShowPreview then
    begin
      if Playing then DrawTargetPreviews(PlayFrame) else DrawTargetPreviews(CurFrame);
    end;
    if Dirty <> WasDirty then DrawBottomBar;
    DrawColorPanel;
  end;
end;

procedure AdjustEditColor(Ch, Delta: Integer);
var
  R, G, B, OldDot, NewDisp: Integer;
  WasDirty, DispChanged: Boolean;
begin
  EditCh := Ch;
  R := PalR[CurColor];
  G := PalG[CurColor];
  B := PalB[CurColor];
  if Ch = 0 then R := StepChan(R, Delta)
  else if Ch = 1 then G := StepChan(G, Delta)
  else B := StepChan(B, Delta);
  if (R = PalR[CurColor]) and (G = PalG[CurColor]) and (B = PalB[CurColor]) then
  begin
    DrawColorPanel;
    Exit;
  end;
  if not CanSetPalette(CurColor, R, G, B) then
  begin
    DrawColorPanel;
    Exit;
  end;
  if UndoIdx <> CurColor then
  begin
    UndoIdx := CurColor;
    UndoR := PalR[CurColor];
    UndoG := PalG[CurColor];
    UndoB := PalB[CurColor];
    UndoWasDirty := Dirty;
  end;
  OldDot := ContrastDot(CurColor);
  PalR[CurColor] := Byte(R);
  PalG[CurColor] := Byte(G);
  PalB[CurColor] := Byte(B);
  DispChanged := False;
  if DirectColor then
  begin
    NewDisp := RGBToColor(R, G, B);
    if NewDisp <> DispCol[CurColor] then
    begin
      DispCol[CurColor] := NewDisp;
      DispChanged := True;
    end;
  end
  else
    SetRGBPalette(CurColor, R, G, B);
  WasDirty := Dirty;
  if (R = UndoR) and (G = UndoG) and (B = UndoB) then
  begin
    UndoIdx := -1;
    Dirty := UndoWasDirty;
  end
  else
    Dirty := True;
  if UpdateUiColors then
    RedrawAll
  else
  begin
    UpdateTargetPreviewCols;
    if DispChanged then
      RepaintColor(CurColor)
    else if (CurColor = TransCol) and (ContrastDot(CurColor) <> OldDot) then
    begin
      DrawFullFrame;
      DrawPalette;
    end
    else if ShowPreview then
    begin
      if Playing then DrawTargetPreviews(PlayFrame) else DrawTargetPreviews(CurFrame);
    end;
    if Dirty <> WasDirty then DrawBottomBar;
    DrawColorPanel;
  end;
end;

procedure HandleMouse;
var
  MX, MY, Btn, GX, GY, PC, PR, NewCol, C, RY: Integer;
  Clicked: Boolean;
begin
  if not HasMouse then Exit;
  GetMouseState(MX, MY, Btn);
  if (Btn and (MouseLeftButton or MouseRightButton)) = 0 then
  begin
    PrevBtn := 0;
    Exit;
  end;
  Clicked := PrevBtn = 0;
  PrevBtn := Btn;
  if (MX < 0) or (MY < 0) then Exit;

  if InBox(MX, MY, GridX, GridY, FrameW * CellSize, FrameH * CellSize) then
  begin
    if PalFocus then SetPalFocus(False);
    GX := (MX - GridX) div CellSize;
    GY := (MY - GridY) div CellSize;
    MoveCursor(GX, GY);
    if (Btn and MouseRightButton) <> 0 then
      SetCell(GX, GY, EraseCol)
    else
      SetCell(GX, GY, CurColor);
  end
  else if Clicked and InBox(MX, MY, PalX, PalY, 4 * PalCell, 4 * PalCell) then
  begin
    PC := (MX - PalX) div PalCell;
    PR := (MY - PalY) div PalCell;
    NewCol := PR * 4 + PC;
    if (NewCol >= 0) and (NewCol <= 15) then
    begin
      if (Btn and MouseRightButton) <> 0 then
        SetBgColor(NewCol)
      else if NewCol <> CurColor then
      begin
        CurColor := NewCol;
        DrawPalette;
        if EditingColor then DrawColorPanel;
      end;
    end;
  end
  else if Clicked and InBox(MX, MY, PrevX, PrevY, ScrW - PrevX, StatusY - PrevY) then
    SetBgColor(CurColor)
  else if Clicked and (MY >= ScrH - 11) and (MY < ScrH) then
    DoSave(True)
  else if Clicked and EditingColor then
  begin
    if PalFocus then SetPalFocus(False);
    for C := 0 to 2 do
    begin
      RY := BtnY + 16 + C * 16;
      if InBox(MX, MY, BtnX - 2, RY - 2, 14, 12) then
      begin
        if EditCh <> C then begin EditCh := C; DrawColorPanel; end;
      end
      else if InBox(MX, MY, BtnX + 14, RY - 2, 20, 12) then
        AdjustEditColor(C, -17)
      else if InBox(MX, MY, BtnX + 36, RY - 2, 18, 12) then
        AdjustEditColor(C, -1)
      else if InBox(MX, MY, BtnX + 56, RY - 2, 18, 12) then
        AdjustEditColor(C, 1)
      else if InBox(MX, MY, BtnX + 76, RY - 2, 20, 12) then
        AdjustEditColor(C, 17);
    end;
    if InBox(MX, MY, BtnX - 2, BtnY + 66, 48, 12) then
      EndEditColor
    else if InBox(MX, MY, BtnX + 48, BtnY + 66, 48, 12) then
      UndoEditColor;
  end
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY - 2, 18, 12) then
    DoPrevFrame
  else if Clicked and InBox(MX, MY, BtnX + 18, BtnY - 2, 18, 12) then
    DoNextFrame
  else if Clicked and InBox(MX, MY, BtnX + 38, BtnY - 2, 18, 12) then
    TogglePlay
  else if Clicked and InBox(MX, MY, BtnX + 58, BtnY - 2, 18, 12) then
    AddFrame
  else if Clicked and InBox(MX, MY, BtnX + 78, BtnY - 2, 18, 12) then
    DeleteFrame
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 14, 31, 12) then
    DoTransform(Pix8TransformFlipX)
  else if Clicked and InBox(MX, MY, BtnX + 31, BtnY + 14, 31, 12) then
    DoTransform(Pix8TransformFlipY)
  else if Clicked and InBox(MX, MY, BtnX + 64, BtnY + 14, 32, 12) then
    DoTransform(Pix8TransformRot90)
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 32, 98, 12) then
    StartEditColor
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 48, 98, 12) then
    ToggleTransp
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 64, 98, 12) then
    DoResize
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 82, 98, 12) then
    DoSave(False)
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 98, 98, 12) then
    DoQuit;
end;

procedure HandleKey;
var
  Ch: Char;
begin
  if not KeyPressed then Exit;
  StatusMsg := '';
  Ch := ReadKey;
  if EditingColor then
  begin
    if Ch = #0 then
    begin
      Ch := ReadKey;
      if PalFocus then
      begin
        case Ord(Ch) of
          72: MovePalette(0, -1);
          80: MovePalette(0, 1);
          75: MovePalette(-1, 0);
          77: MovePalette(1, 0);
        end;
      end
      else
      begin
        case Ord(Ch) of
          72: begin EditCh := (EditCh + 2) mod 3; DrawColorPanel; end;
          80: begin EditCh := (EditCh + 1) mod 3; DrawColorPanel; end;
          75: AdjustEditColor(EditCh, -1);
          77: AdjustEditColor(EditCh, 1);
          73: AdjustEditColor(EditCh, 17);
          81: AdjustEditColor(EditCh, -17);
        end;
      end;
      Exit;
    end;
    if Ch = #9 then
    begin
      SetPalFocus(not PalFocus);
      Exit;
    end;
    if PalFocus then
    begin
      case Ch of
        #13, #10, ' ': SetPalFocus(False);
        #27, 'd', 'D', 'q', 'Q': EndEditColor;
        'u', 'U': UndoEditColor;
        'i', 'I': MovePalette(0, -1);
        'k', 'K': MovePalette(0, 1);
        'j', 'J': MovePalette(-1, 0);
        'l', 'L': MovePalette(1, 0);
        'r', 'R': begin EditCh := 0; SetPalFocus(False); end;
        'g', 'G': begin EditCh := 1; SetPalFocus(False); end;
        'b', 'B': begin EditCh := 2; SetPalFocus(False); end;
      end;
      Exit;
    end;
    case Ch of
      #13, #10, ' ', #27, 'd', 'D', 'q', 'Q': EndEditColor;
      'u', 'U': UndoEditColor;
      'r', 'R': begin EditCh := 0; DrawColorPanel; end;
      'g', 'G': begin EditCh := 1; DrawColorPanel; end;
      'b', 'B': begin EditCh := 2; DrawColorPanel; end;
      'i', 'I': begin EditCh := (EditCh + 2) mod 3; DrawColorPanel; end;
      'k', 'K': begin EditCh := (EditCh + 1) mod 3; DrawColorPanel; end;
      'j', 'J', '-': AdjustEditColor(EditCh, -1);
      'l', 'L', '+', '=': AdjustEditColor(EditCh, 1);
      '[', '<', '_': AdjustEditColor(EditCh, -17);
      ']', '>': AdjustEditColor(EditCh, 17);
    end;
    Exit;
  end;

  if Ch = #0 then
  begin
    Ch := ReadKey;
    if PalFocus then
    begin
      case Ord(Ch) of
        72: MovePalette(0, -1);
        80: MovePalette(0, 1);
        75: MovePalette(-1, 0);
        77: MovePalette(1, 0);
      end;
    end
    else
    begin
      case Ord(Ch) of
        72: MoveCursor(CurX, CurY - 1);
        80: MoveCursor(CurX, CurY + 1);
        75: MoveCursor(CurX - 1, CurY);
        77: MoveCursor(CurX + 1, CurY);
      end;
    end;
    Exit;
  end;

  case Ch of
    's', 'S': DoSave(False);
    'f', 'F', 'a', 'A': DoSave(True);
    'i', 'I': if PalFocus then MovePalette(0, -1) else MoveCursor(CurX, CurY - 1);
    'k', 'K': if PalFocus then MovePalette(0, 1) else MoveCursor(CurX, CurY + 1);
    'j', 'J': if PalFocus then MovePalette(-1, 0) else MoveCursor(CurX - 1, CurY);
    'l', 'L': if PalFocus then MovePalette(1, 0) else MoveCursor(CurX + 1, CurY);
    ' ', #13: if PalFocus then SetPalFocus(False) else SetCell(CurX, CurY, CurColor);
    'x', 'X', #8, #127: SetCell(CurX, CurY, EraseCol);
    'b', 'B': SetBgColor(CurColor);
    '[': DoPrevFrame;
    ']': DoNextFrame;
    '+', '=': AddFrame;
    '-', '_': DeleteFrame;
    'p', 'P', 'o', 'O': TogglePlay;
    'h', 'H': DoTransform(Pix8TransformFlipX);
    'v', 'V': DoTransform(Pix8TransformFlipY);
    'r', 'R': DoTransform(Pix8TransformRot90);
    ',': DoRoll(-1, 0);
    '.': DoRoll(1, 0);
    '<': DoRoll(0, -1);
    '>': DoRoll(0, 1);
    't', 'T': ToggleTransp;
    'c', 'C': StartEditColor;
    'z', 'Z': DoResize;
    #9: SetPalFocus(not PalFocus);
    '0'..'9':
      begin
        CurColor := Ord(Ch) - Ord('0');
        DrawPalette;
      end;
    'q', 'Q', #27: DoQuit;
  end;
end;

begin
  OpenGraph(320, 240, 64);
  InitPalette;

  FrameW := 16;
  FrameH := 16;
  NumFrames := 1;
  CurFrame := 0;
  CurX := 0;
  CurY := 0;
  if IsolatedUi then
  begin
    CurColor := 15;
    BgColor := 0;
  end
  else
  begin
    CurColor := UiFg;
    BgColor := UiBg;
  end;
  TransCol := -1;
  PrevBtn := 0;
  Dirty := False;
  Playing := False;
  EditingColor := False;
  UndoWasDirty := False;
  PalFocus := False;
  UndoIdx := -1;
  EditCh := 0;
  StatusMsg := '';
  FileName := '';
  ClearAllPixels;

  if ParamCount >= 1 then
  begin
    FileName := ParamStr(1);
    if FileExists(FileName) then
    begin
      if not LoadTga(FileName) then
      begin
        if StatusMsg = '' then StatusMsg := 'Load failed';
      end;
    end;
  end;

  HasMouse := DetectMouse > 0;
  if HasMouse then InitMouse;

  RedrawAll;
  Running := True;
  LastAnimMs := GetTickCount;

  while Running do
  begin
    HandleMouse;
    HandleKey;
    if Playing and (NumFrames > 1) then
    begin
      if GetTickCount - LastAnimMs >= 150.0 then
      begin
        LastAnimMs := GetTickCount;
        PrevFrame := PlayFrame;
        PlayFrame := (PlayFrame + 1) mod NumFrames;
        DiffPreview(PrevFrame, PlayFrame);
      end;
    end;
    Delay(15);
  end;

  if HasMouse then DoneMouse;
  CloseGraph;
end.
