{ mcp_agon.inc - Agon MOSlet resident IDE runner config for mcp }

{$l agon_p.ir4}

const
  TestDir = '/pasta84/tests/';
  HostRoute = '                           Agon ---> Agon';
  PanoTool = 'pano.bin';
  PastaTool = 'pasta80.bin';
  Ir4cTool = 'ir4c.bin';
  Ir4cFlags = '--verbose -t agon -I /pasta84/rtl -I /lib -o ';
  ToolPrefix = '/mos/';
  IdeBanner = 'I wish I could get eZ80 support in Spectrum Next for Christmas...';
