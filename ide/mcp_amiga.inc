{ mcp_amiga.inc - AmigaOS CLI IDE runner config for mcp }

{$l amiga_p.ir4}

const
  TestDir = 'DH0:tests/';
  HostRoute = '                           Amiga ---> Amiga';
  PanoTool = 'pano';
  PastaTool = 'pasta80';
  Ir4cTool = 'ir4c';
  Ir4cFlags = '--verbose -t amiga -I DH0:rtl -I DH0:lib -o ';
  ToolPrefix = 'C:';
  IdeBanner = 'Welcome to PASTA/80 on AmigaOS!';
