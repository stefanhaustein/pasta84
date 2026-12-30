program Tela;

{$A+,U-}
{$i graph.pas}
{$i mouse.pas}
{$i sysutils.pas}

const
  MaxPixels = 8192;
  MaxDim    = 64;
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

var
  PalR, PalG, PalB: array[0..15] of Byte;
  DispCol: array[0..15] of Integer;
  PalDepth: Integer;
  DirectColor, CanEditPal, IsolatedUi: Boolean;
  UiBg, UiMid, UiFg: Integer;
  Pixels: array[0..8191] of Byte;
  TempBuf: array[0..8191] of Byte;
  FileName: String[64];
  StatusMsg: String[40];
  ScrW, ScrH: Integer;
  GridX, GridY, CellSize: Integer;
  PrevX, PrevY, PalX, PalY, PalCell: Integer;
  StatusY, BtnX, BtnY: Integer;
  ShowPreview: Boolean;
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

procedure InitPalette;
var
  I, R, G, B: Integer;
begin
  PalDepth := GetPaletteDepth;
  DirectColor := (PalDepth = 0) and (GetMaxColor > 15);
  CanEditPal := (PalDepth > 0) or DirectColor;
  IsolatedUi := ((GetMaxColor >= 18) and (PalDepth > 0)) or DirectColor;
  if DirectColor then
  begin
    for I := 0 to 15 do
    begin
      PalR[I] := DefPalR[I];
      PalG[I] := DefPalG[I];
      PalB[I] := DefPalB[I];
      DispCol[I] := RGBToColor(PalR[I], PalG[I], PalB[I]);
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
  Hdr: array[0..17] of Byte;
  IDBuf: array[0..7] of Byte;
  SrcR, SrcG, SrcB, CMap: array[0..255] of Byte;
  Freq: array[0..255] of Integer;
  I, J, IDLen, CMapLen, CMapBytes, W, H, TagFrames, Row, Col, SrcRow: Integer;
  TotalPx, UsedCnt, Slot, BestIdx, BestCnt: Integer;
  B, R, G, Bl, Desc: Byte;
  Err: Byte;
begin
  LoadTga := False;
  {$I-}
  Assign(F, Name);
  Reset(F);
  Err := IOResult;
  {$I+}
  if Err <> 0 then Exit;

  {$I-}
  for I := 0 to 17 do
  begin
    if Eof(F) then begin Close(F); Err := IOResult; Exit; end;
    Read(F, Hdr[I]);
  end;
  Err := IOResult;
  {$I+}
  if Err <> 0 then begin Close(F); Exit; end;

  if (Hdr[1] <> 1) or (Hdr[2] <> 1) or (Hdr[16] <> 8) then
  begin
    {$I-} Close(F); Err := IOResult; {$I+}
    StatusMsg := 'Need 8-bit indexed TGA';
    Exit;
  end;

  IDLen := Hdr[0];
  CMapLen := Hdr[5] + Integer(Hdr[6]) * 256;
  CMapBytes := Hdr[7] div 8;
  W := Hdr[12] + Integer(Hdr[13]) * 256;
  H := Hdr[14] + Integer(Hdr[15]) * 256;
  Desc := Hdr[17];

  if (W < 1) or (W > MaxDim) or (H < 1) or (H > (MaxPixels div W)) or
     (CMapLen < 1) or (CMapLen > 256) or (CMapBytes < 3) then
  begin
    {$I-} Close(F); Err := IOResult; {$I+}
    StatusMsg := 'Unsupported TGA size';
    Exit;
  end;

  for I := 0 to 7 do IDBuf[I] := 0;
  {$I-}
  for I := 0 to IDLen - 1 do
  begin
    if Eof(F) then Break;
    Read(F, B);
    if I < 8 then IDBuf[I] := B;
  end;

  for I := 0 to CMapLen - 1 do
  begin
    Read(F, Bl);
    Read(F, G);
    Read(F, R);
    for J := 4 to CMapBytes do
      Read(F, B);
    SrcR[I] := R;
    SrcG[I] := G;
    SrcB[I] := Bl;
  end;

  ClearAllPixels;
  for Row := 0 to H - 1 do
  begin
    if (Desc and $20) <> 0 then
      SrcRow := Row
    else
      SrcRow := H - 1 - Row;
    for Col := 0 to W - 1 do
    begin
      if Eof(F) then Break;
      Read(F, B);
      if B < CMapLen then
        Pixels[SrcRow * W + Col] := B
      else
        Pixels[SrcRow * W + Col] := 0;
    end;
  end;
  Close(F);
  Err := IOResult;
  {$I+}

  FrameW := W;
  FrameH := H;
  NumFrames := 1;
  TransCol := -1;
  if (IDLen >= 6) and (IDBuf[0] = Ord('T')) and (IDBuf[1] = Ord('E')) and
     (IDBuf[2] = Ord('L')) and (IDBuf[3] = Ord('A')) then
  begin
    TagFrames := IDBuf[4] + Integer(IDBuf[5]) * 256;
    if (TagFrames > 0) and ((H mod TagFrames) = 0) and
       ((H div TagFrames) > 0) then
    begin
      NumFrames := TagFrames;
      FrameH := H div NumFrames;
    end;
    if IDLen >= 7 then
      TransCol := IDBuf[6];
  end;

  TotalPx := W * H;
  if CanEditPal then
  begin
    if CMapLen <= 16 then
    begin
      for I := 0 to CMapLen - 1 do
      begin
        PalR[I] := SrcR[I];
        PalG[I] := SrcG[I];
        PalB[I] := SrcB[I];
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
            PalR[Slot] := SrcR[I];
            PalG[Slot] := SrcG[I];
            PalB[Slot] := SrcB[I];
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
          PalR[0] := SrcR[TransCol];
          PalG[0] := SrcG[TransCol];
          PalB[0] := SrcB[TransCol];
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
          PalR[Slot] := SrcR[BestIdx];
          PalG[Slot] := SrcG[BestIdx];
          PalB[Slot] := SrcB[BestIdx];
          Freq[BestIdx] := -1;
          Inc(Slot);
        end;
        ApplyPalette;
        for I := 0 to CMapLen - 1 do
          CMap[I] := ClosestPalColor(SrcR[I], SrcG[I], SrcB[I]);
        if (TransCol >= 0) and (TransCol < CMapLen) then
          CMap[TransCol] := 0;
        StatusMsg := 'Reduced to 16 colors';
      end;
      for I := 0 to TotalPx - 1 do
        Pixels[I] := CMap[Pixels[I]];
      if (TransCol >= 0) and (TransCol < CMapLen) then
        TransCol := CMap[TransCol];
    end;
  end
  else
  begin
    for I := 0 to CMapLen - 1 do
      CMap[I] := ClosestPalColor(SrcR[I], SrcG[I], SrcB[I]);
    for I := 0 to TotalPx - 1 do
      Pixels[I] := CMap[Pixels[I]];
    if (TransCol >= 0) and (TransCol < CMapLen) then
      TransCol := CMap[TransCol];
  end;

  if (TransCol >= 16) then TransCol := -1;
  CurFrame := 0;
  CurX := 0;
  CurY := 0;
  Dirty := False;
  LoadTga := Err = 0;
end;

function SaveTga(Name: String): Boolean;
var
  F: file of Byte;
  Hdr: array[0..17] of Byte;
  I, TotalH, TotalPx: Integer;
  B, Err: Byte;
begin
  SaveTga := False;
  if Name = '' then Exit;

  for I := 0 to 17 do Hdr[I] := 0;
  TotalH := FrameH * NumFrames;
  if TransCol >= 0 then
    Hdr[0] := 7
  else if NumFrames > 1 then
    Hdr[0] := 6;
  Hdr[1] := 1;            { ColorMapType = 1 }
  Hdr[2] := 1;            { ImageType = uncompressed color-mapped }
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
  TotalPx := FrameW * TotalH;
  for I := 0 to TotalPx - 1 do
    Write(F, Pixels[I]);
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
  ShowPreview := (FrameW <= 32) and (FrameH <= 32);
  PrevX := RightX + 56;
  PrevY := 2;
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
  FillBox(PrevX, PrevY, FrameW + 4, FrameH + 4, BgDisp);
  Base := FrameIdx * FrameBytes;
  for Y := 0 to FrameH - 1 do
    for X := 0 to FrameW - 1 do
      PutPixel(PrevX + 2 + X, PrevY + 2 + Y,
               PreviewPixelCol(Pixels[Base + Y * FrameW + X]));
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
          PutPixel(PrevX + 2 + X, PrevY + 2 + Y, PreviewPixelCol(Idx));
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

  DrawButtonOpt(BtnX, BtnY + 18, 96, 'Color', 1, False, CanEditPal);
  DrawButtonOpt(BtnX, BtnY + 34, 96, 'Transparent', 1, False, True);
  DrawButtonOpt(BtnX, BtnY + 50, 96, 'Size:' + WS + 'x' + HS, 3, False, True);
  DrawButtonOpt(BtnX, BtnY + 68, 96, 'Save', 1, False, True);
  DrawButtonOpt(BtnX, BtnY + 84, 96, 'Quit', 1, False, True);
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
        PutPixel(PrevX + 2 + X, PrevY + 2 + Y, PreviewPixelCol(NewCol));
    end;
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
          PutPixel(PrevX + 2 + X, PrevY + 2 + Y, PreviewPixelCol(NewCol));
      end;
    end;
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
    PutPixel(PrevX + 2 + X, PrevY + 2 + Y, PreviewPixelCol(Col));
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
          PutPixel(PrevX + 2 + X, PrevY + 2 + Y, PreviewPixelCol(NewCol));
      end;
    end;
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
  if ShowPreview then
    FillBox(PrevX, PrevY, FrameW + 4, FrameH + 4, UiBg)
  else
    FillBox(PrevX, PrevY, 36, 36, UiBg);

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
  FillBox(BtnX - 2, BtnY - 2, 98, 98, UiBg);
  DrawColorPanel;
end;

procedure EndEditColor;
begin
  if not EditingColor then Exit;
  EditingColor := False;
  PalFocus := False;
  DrawCursorBox(True);
  DrawPalette;
  FillBox(BtnX - 2, BtnY - 2, 98, 98, UiBg);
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
    if DispChanged then
      RepaintColor(Idx)
    else if (Idx = TransCol) and (ContrastDot(Idx) <> OldDot) then
    begin
      DrawFullFrame;
      DrawPalette;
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
    if DispChanged then
      RepaintColor(CurColor)
    else if (CurColor = TransCol) and (ContrastDot(CurColor) <> OldDot) then
    begin
      DrawFullFrame;
      DrawPalette;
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
  else if Clicked and InBox(MX, MY, PrevX, PrevY, 36, 36) then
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
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 16, 98, 12) then
    StartEditColor
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 32, 98, 12) then
    ToggleTransp
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 48, 98, 12) then
    DoResize
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 66, 98, 12) then
    DoSave(False)
  else if Clicked and InBox(MX, MY, BtnX - 2, BtnY + 82, 98, 12) then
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
