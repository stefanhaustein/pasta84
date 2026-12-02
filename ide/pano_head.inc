{ pano_head.inc - Shared constants, globals, and key table for pano }

{$i ide_proto.inc}

const
  MaxLines   = 1000;
  ViewTop    = 2;
  HorizStep  = 20;

  evNone   = 0;
  evChar   = 1;
  evUp     = 2;
  evDown   = 3;
  evLeft   = 4;
  evRight  = 5;
  evHome   = 6;
  evEnd    = 7;
  evPgUp   = 8;
  evPgDn   = 9;
  evEnter  = 10;
  evBacksp = 11;
  evDel    = 12;
  evExit   = 13;
  evWrite  = 14;
  evCut    = 15;
  evUncut  = 16;
  evTab     = 17;
  evEsc     = 18;
  evCancel  = 19;
  evCompile = 20;
  evRun     = 21;

type
  PString = ^String;

var
  ScrCols, ScrRows, VisCols: Integer;
  ViewRows, HalfPage: Integer;
  StatusRow, HelpRow1, HelpRow2: Integer;
  Lines: array[1..MaxLines] of PString;
  FileName: TFileName;
  CurLine: String;
  CurLineDirty: Boolean;
  CutLine: String;
  HasCut: Boolean;
  CurRow, CurCol: Integer;
  TopLine, ColOffset: Integer;
  TotalLines: Integer;
  Modified: Boolean;
  StatusMsg: TStatusMsg;
  StatusError: Boolean;
  Running: Boolean;
  LastRightWidth: Integer;
  HdrPosDirty: Boolean;

function MemAvailKB: Integer; external 'pas_memavail_kb';

function DecodeCommonKey(Ch: Char): Integer;
begin
  case Ch of
    #1:   DecodeCommonKey := evHome;
    #3:   DecodeCommonKey := evCancel;
    #4:   DecodeCommonKey := evDel;
    #5:   DecodeCommonKey := evEnd;
    #8:   DecodeCommonKey := evBacksp;
    #9:   DecodeCommonKey := evTab;
    #11:  DecodeCommonKey := evCut;
    #13:  DecodeCommonKey := evEnter;
    #15:  DecodeCommonKey := evWrite;
    #21:  DecodeCommonKey := evUncut;
    #22:  DecodeCommonKey := evPgDn;
    #24:  DecodeCommonKey := evExit;
    #25:  DecodeCommonKey := evPgUp;
    #127: DecodeCommonKey := evBacksp;
  else
    if (Ch >= #32) and (Ch <= #126) then
      DecodeCommonKey := evChar
    else
      DecodeCommonKey := evNone;
  end;
end;
