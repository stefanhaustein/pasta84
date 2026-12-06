{ mcp_arm64.inc - macOS ARM64 JIT IDE runner config for mcp }

{$l arm64_p.ir4}

const
  TestDir = 'pasta84/tests/';
  HostRoute = '                          ARM64 ---> ARM64';
  PanoTool = 'pano';
  PastaTool = 'pasta80';
  Ir4cTool = 'ir4c';
  Ir4cFlags = '--verbose -t arm64 -I pasta84/rtl -I lib -o ';
  ToolPrefix = '';
  IdeBanner = 'Welcome to PASTA/80 on ARM64!';
