{ mcp_x16gs.inc - Commander X16GS resident Bank $F0 IDE & selftest config }

{$l x16gs_p.ir4}

const
  TestDir = 'pasta84/tests/';
  HostRoute = '                          X16GS ---> X16GS';
  PanoTool = 'PANO.PRG';
  PastaTool = 'PASTA80.PRG';
  Ir4cTool = 'IR4C.PRG';
  Ir4cFlags = '--verbose -t x16gs -I pasta84/rtl -I lib -o ';
  ToolPrefix = '';
  IdeBanner = '';
