{ mcp_web.inc - Web VM IDE runner config for mcp }

const
  TestDir = '/pasta84/tests/';
  HostRoute = '                            Web ---> Web';
  PanoTool = 'pano.bc';
  PastaTool = 'pasta80.bc';
  Ir4cTool = 'ir4c.bc';
  Ir4cFlags = '--verbose -t bc32 --platform web -I /pasta84/rtl -I /lib -o ';
  ToolPrefix = '/bin/';
  IdeBanner = 'Welcome to PASTA/80 on the Web!';
