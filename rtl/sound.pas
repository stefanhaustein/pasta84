(* PASTA/80 Sound Effects declarations *)
{$l sound_p.ir4}

procedure SfxPlay(Ch, Freq, Vol, Env, Dur: Integer); external 'sfxplay';
procedure SfxStop(Ch: Integer); external 'sfxstop';
procedure SfxTick; external 'sfxtick';
