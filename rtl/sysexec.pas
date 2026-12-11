(* PASTA/80 SysExec declarations *)
{$l sysexec_p.ir4}

function SysExec(Cmd, Args: String): Integer; external 'pas_sysexec';
