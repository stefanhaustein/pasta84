program Tela;

{$A+,U-}
{$i graph.pas}
{$i mouse.pas}
{$i sysutils.pas}

const
  MaxPixels = 8192;
  MaxDim    = 64;
  { Standard PASTA/80 16-color RGBI palette: R, G, B (0..255) }
  PalR: array[0..15] of Byte = (
      0,   0, 255, 255,   0,   0, 255, 170,
     85,  85, 255, 255,  85,  85, 255, 255
  );
  PalG: array[0..15] of Byte = (
      0,   0,   0,   0, 255, 255, 255, 170,
     85,  85,  85,  85, 255, 255, 255, 255
  );
  PalB: array[0..15] of Byte = (
      0, 255,   0, 255,   0, 255,   0, 170,
     85, 255,  85, 255,  85, 255,  85, 255
  );

var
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
  Dirty, Playing, HasMouse, Running: Boolean;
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
  MaxFrameH := (ScrH - 26) div 2;
end;

function PreviewPixelCol(Col: Integer): Integer;
begin
  if (TransCol >= 0) and (Col = TransCol) then
    PreviewPixelCol := BgColor
  else
    PreviewPixelCol := Col;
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
  SetColor(Col);
  Line(X, Y, X + W - 1, Y);
  Line(X + W - 1, Y, X + W - 1, Y + H - 1);
  Line(X + W - 1, Y + H - 1, X, Y + H - 1);
  Line(X, Y + H - 1, X, Y);
end;

procedure FillBox(X, Y, W, H, Col: Integer);
var
  Row: Integer;
begin
  SetColor(Col);
  for Row := 0 to H - 1 do
    Line(X, Y + Row, X + W - 1, Y + Row);
end;

function ClosestRgbColor(R, G, B: Integer): Byte;
var
  I, BestI: Integer;
  DR, DG, DB, Dist, BestDist: Integer;
begin
  BestI := 0;
  BestDist := 32767;
  for I := 0 to 15 do
  begin
    DR := (R - Integer(PalR[I])) shr 2;
    DG := (G - Integer(PalG[I])) shr 2;
    DB := (B - Integer(PalB[I])) shr 2;
    Dist := DR * DR + DG * DG + DB * DB;
    if Dist < BestDist then
    begin
      BestDist := Dist;
      BestI := I;
    end;
  end;
  ClosestRgbColor := Byte(BestI);
end;

function LoadTga(Name: String): Boolean;
var
  F: file of Byte;
  Hdr: array[0..17] of Byte;
  IDBuf: array[0..7] of Byte;
  CMap: array[0..255] of Byte;
  I, J, IDLen, CMapLen, CMapBytes, W, H, TagFrames, Row, Col, SrcRow: Integer;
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
     (CMapLen > 256) or (CMapBytes < 3) then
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
    CMap[I] := ClosestRgbColor(R, G, Bl);
  end;
  if CMapLen > 0 then CMap[0] := 0;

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
        Pixels[SrcRow * W + Col] := CMap[B]
      else
        Pixels[SrcRow * W + Col] := B and 15;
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
    SaveTga := True;
  end;
end;

procedure ComputeLayout;
var
  MaxGridW, MaxGridH, CellW, CellH, RightX: Integer;
begin
  ScrW := GetMaxX + 1;
  ScrH := GetMaxY + 1;
  MaxGridH := ScrH - 26;
  MaxGridW := ScrW - 120;
  CellW := MaxGridW div FrameW;
  CellH := MaxGridH div FrameH;
  if CellW < CellH then CellSize := CellW else CellSize := CellH;
  if CellSize > 12 then CellSize := 12;
  if CellSize < 2 then CellSize := 2;

  GridX := 8;
  GridY := 8;
  RightX := ((ScrW - 104) div 8) * 8;

  PalX := RightX;
  PalCell := 12;
  PalY := 8;
  ShowPreview := (FrameW <= 32) and (FrameH <= 32);
  PrevX := RightX + 56;
  PrevY := 8;
  StatusY := 64;
  BtnX := RightX;
  BtnY := 80;
end;

procedure DrawGridCell(X, Y: Integer);
var
  Px, Py, Col, DotCol: Integer;
begin
  Col := Pixels[CurFrame * FrameBytes + Y * FrameW + X];
  Px := GridX + X * CellSize;
  Py := GridY + Y * CellSize;
  if CellSize > 3 then
  begin
    FillBox(Px + 1, Py + 1, CellSize - 1, CellSize - 1, Col);
    SetColor(8);
    Line(Px, Py, Px + CellSize - 1, Py);
    Line(Px, Py, Px, Py + CellSize - 1);
  end
  else
    FillBox(Px, Py, CellSize, CellSize, Col);
  if (TransCol >= 0) and (Col = TransCol) then
  begin
    if (Col = 0) or (Col = 1) or (Col = 8) then
      DotCol := 7
    else
      DotCol := Black;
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
  if Show then
    Col := White
  else if CellSize > 3 then
    Col := 8
  else
    Col := Pixels[CurFrame * FrameBytes + CurY * FrameW + CurX];
  DrawRect(Px, Py, CellSize + 1, CellSize + 1, Col);
end;

procedure DrawPreview(FrameIdx: Integer);
var
  X, Y, Base: Integer;
begin
  if not ShowPreview then
  begin
    FillBox(PrevX, PrevY, 36, 36, BgColor);
    Exit;
  end;
  FillBox(PrevX, PrevY, FrameW + 4, FrameH + 4, BgColor);
  Base := FrameIdx * FrameBytes;
  for Y := 0 to FrameH - 1 do
    for X := 0 to FrameW - 1 do
      PutPixel(PrevX + 2 + X, PrevY + 2 + Y,
               PreviewPixelCol(Pixels[Base + Y * FrameW + X]));
end;

procedure DrawPalette;
var
  I, Col, Row, X, Y, DotCol: Integer;
begin
  for I := 0 to 15 do
  begin
    Col := I and 3;
    Row := I shr 2;
    X := PalX + Col * PalCell;
    Y := PalY + Row * PalCell;
    FillBox(X + 1, Y + 1, PalCell - 2, PalCell - 2, I);
    if I = CurColor then
      DrawRect(X, Y, PalCell, PalCell, White)
    else
      DrawRect(X, Y, PalCell, PalCell, 8);
    if (TransCol >= 0) and (I = TransCol) then
    begin
      if (I = 0) or (I = 1) or (I = 8) then
        DotCol := 7
      else
        DotCol := Black;
      FillBox(X + PalCell div 2 - 1, Y + PalCell div 2 - 1, 2, 2, DotCol);
    end;
  end;
end;

procedure DrawButtonCol(X, Y, W, BgCol: Integer; LabelText: String;
                        HotIdx: Integer; Centered: Boolean);
var
  Col, Row, UX: Integer;
begin
  FillBox(X, Y - 1, W, 11, BgCol);
  if Centered then
    Col := (X + (W - Length(LabelText) * 8) div 2 + 4) div 8 + 1
  else
    Col := X div 8 + 1;
  Row := Y div 8 + 1;
  SetColor(Black);
  GotoXY(Col, Row);
  Write(LabelText);
  if (HotIdx >= 1) and (HotIdx <= Length(LabelText)) then
  begin
    UX := (Col + HotIdx - 2) * 8;
    Line(UX, Y + 8, UX + 6, Y + 8);
  end;
end;

procedure DrawButton(X, Y, W: Integer; LabelText: String);
begin
  DrawButtonCol(X, Y, W, 7, LabelText, 0, True);
end;

procedure DrawButtons;
var
  WS, HS: String[8];
begin
  Str(FrameW, WS);
  Str(FrameH, HS);
  DrawButton(BtnX + 5,  BtnY, 14, '<');
  DrawButton(BtnX + 21, BtnY, 14, '>');
  if Playing then
    DrawButtonCol(BtnX + 37, BtnY, 14, 15, 'O', 0, True)
  else
    DrawButtonCol(BtnX + 37, BtnY, 14, 7, 'O', 0, True);
  DrawButton(BtnX + 53, BtnY, 14, '+');
  DrawButton(BtnX + 69, BtnY, 14, '-');

  DrawButtonCol(BtnX, BtnY + 16, 96, 7, 'Size:' + WS + 'x' + HS, 3, False);

  if TransCol >= 0 then
    DrawButtonCol(BtnX, BtnY + 32, 96, 15, 'Transparent', 1, False)
  else
    DrawButtonCol(BtnX, BtnY + 32, 96, 7, 'Transparent', 1, False);

  DrawButtonCol(BtnX, BtnY + 48, 96, 7, 'Save', 1, False);
  DrawButtonCol(BtnX, BtnY + 64, 96, 7, 'Quit', 1, False);
end;

procedure DrawFrameLabel;
var
  S1, S2: String;
begin
  Str(CurFrame + 1, S1);
  Str(NumFrames, S2);
  FillBox(PalX + 56, StatusY, ScrW - PalX - 56, 8, Black);
  SetColor(White);
  GotoXY(PalX div 8 + 8, StatusY div 8 + 1);
  Write(S1 + '/' + S2);
end;

procedure DrawBottomBar;
var
  Title: String;
begin
  FillBox(0, ScrH - 16, ScrW, 12, Black);
  SetColor(White);
  GotoXY(1, (ScrH div 8) - 1);
  if StatusMsg <> '' then
    Write(StatusMsg)
  else
  begin
    if FileName = '' then
      Title := '[untitled]'
    else
      Title := FileName;
    if Dirty then Title := Title + '*';
    Write('File: ', Title);
    Line(0, ScrH - 8, 6, ScrH - 8);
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
  TextBackground(Black);
  SetColor(White);
  ClrScr;
  ComputeLayout;
  DrawFullFrame;
  DrawRect(GridX, GridY, FrameW * CellSize + 1, FrameH * CellSize + 1, 7);
  DrawPalette;
  DrawButtons;
  SetColor(White);
  GotoXY(PalX div 8 + 1, StatusY div 8 + 1);
  Write('Frame: ');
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
      FillBox(0, ScrH - 16, ScrW, 12, Black);
      SetColor(White);
      GotoXY(1, (ScrH div 8) - 1);
      Write(Prompt + Buf + '_');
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
begin
  NameBuf := FileName;
  if AskName or (NameBuf = '') then
  begin
    if not PromptText('Save as: ', NameBuf) then Exit;
    if NameBuf = '' then Exit;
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
  OldF := PlayFrame;
  Playing := not Playing;
  PlayFrame := CurFrame;
  LastAnimMs := GetTickCount;
  if not Playing then DiffPreview(OldF, CurFrame);
  DrawButtons;
end;

procedure ToggleTransp;
begin
  if TransCol = CurColor then
    TransCol := -1
  else
    TransCol := CurColor;
  DrawFullFrame;
  DrawPalette;
  DrawButtons;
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
    FillBox(0, ScrH - 16, ScrW, 12, Black);
    SetColor(White);
    GotoXY(1, (ScrH div 8) - 1);
    Write('Discard unsaved changes (y/n)?');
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
  WS, HS: String[8];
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

  FillBox(GridX, GridY, FrameW * CellSize + 1, FrameH * CellSize + 1, Black);
  if ShowPreview then
    FillBox(PrevX, PrevY, FrameW + 4, FrameH + 4, Black)
  else
    FillBox(PrevX, PrevY, 36, 36, Black);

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
  DrawRect(GridX, GridY, FrameW * CellSize + 1, FrameH * CellSize + 1, 7);
  Str(FrameW, WS);
  Str(FrameH, HS);
  DrawButtonCol(BtnX, BtnY + 16, 96, 7, 'Size:' + WS + 'x' + HS, 3, False);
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

procedure HandleMouse;
var
  MX, MY, Btn, GX, GY, PC, PR, NewCol: Integer;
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
      end;
    end;
  end
  else if Clicked and InBox(MX, MY, PrevX, PrevY, 36, 36) then
    SetBgColor(CurColor)
  else if Clicked and (MY >= ScrH - 16) and (MY < ScrH - 4) then
    DoSave(True)
  else if Clicked and InBox(MX, MY, BtnX + 5, BtnY - 2, 14, 12) then
    DoPrevFrame
  else if Clicked and InBox(MX, MY, BtnX + 21, BtnY - 2, 14, 12) then
    DoNextFrame
  else if Clicked and InBox(MX, MY, BtnX + 37, BtnY - 2, 14, 12) then
    TogglePlay
  else if Clicked and InBox(MX, MY, BtnX + 53, BtnY - 2, 14, 12) then
    AddFrame
  else if Clicked and InBox(MX, MY, BtnX + 69, BtnY - 2, 14, 12) then
    DeleteFrame
  else if Clicked and InBox(MX, MY, BtnX, BtnY + 14, 96, 12) then
    DoResize
  else if Clicked and InBox(MX, MY, BtnX, BtnY + 30, 96, 12) then
    ToggleTransp
  else if Clicked and InBox(MX, MY, BtnX, BtnY + 46, 96, 12) then
    DoSave(False)
  else if Clicked and InBox(MX, MY, BtnX, BtnY + 62, 96, 12) then
    DoQuit;
end;

procedure HandleKey;
var
  Ch: Char;
begin
  if not KeyPressed then Exit;
  StatusMsg := '';
  Ch := ReadKey;
  if Ch = #0 then
  begin
    Ch := ReadKey;
    case Ord(Ch) of
      72: MoveCursor(CurX, CurY - 1);
      80: MoveCursor(CurX, CurY + 1);
      75: MoveCursor(CurX - 1, CurY);
      77: MoveCursor(CurX + 1, CurY);
    end;
    Exit;
  end;

  case Ch of
    's', 'S': DoSave(False);
    'f', 'F', 'a', 'A': DoSave(True);
    'i', 'I': MoveCursor(CurX, CurY - 1);
    'k', 'K': MoveCursor(CurX, CurY + 1);
    'j', 'J': MoveCursor(CurX - 1, CurY);
    'l', 'L': MoveCursor(CurX + 1, CurY);
    ' ', #13: SetCell(CurX, CurY, CurColor);
    'x', 'X', #8, #127: SetCell(CurX, CurY, EraseCol);
    '[': DoPrevFrame;
    ']': DoNextFrame;
    '+', '=': AddFrame;
    '-', '_': DeleteFrame;
    'p', 'P', 'o', 'O': TogglePlay;
    't', 'T': ToggleTransp;
    'z', 'Z': DoResize;
    #9:
      begin
        CurColor := (CurColor + 1) and 15;
        DrawPalette;
      end;
    '0'..'9':
      begin
        CurColor := Ord(Ch) - Ord('0');
        DrawPalette;
      end;
    'q', 'Q', #27: DoQuit;
  end;
end;

begin
  FrameW := 16;
  FrameH := 16;
  NumFrames := 1;
  CurFrame := 0;
  CurX := 0;
  CurY := 0;
  CurColor := 15;
  BgColor := 0;
  TransCol := -1;
  PrevBtn := 0;
  Dirty := False;
  Playing := False;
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

  OpenGraph(320, 240, 16);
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
