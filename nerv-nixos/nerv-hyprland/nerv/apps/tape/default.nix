# Tape: one deck for all music. It shows and drives the player that you already use (Spotify, Firefox, mpv and others) and changes none of them.
# It is a part of the wall program, so a closed deck costs nothing and needs no program of its own.
{ config, lib, pkgs, ... }:

let cfg = config.nerv.tape; in
{
  options.nerv.tape = {
    enable = lib.mkOption { type = lib.types.bool; default = true; description = "The music deck Tape."; };
    key = lib.mkOption { type = lib.types.nullOr lib.types.str; default = "SUPER + M"; description = "Key that opens and closes the deck. null = no key."; };
  };
  config = lib.mkIf (config.nerv.enable && cfg.enable) {
    nerv.parts.tape = ./.;
    environment.etc."nerv-add/tape.lua" = lib.mkIf (cfg.key != null) {
      text = ''hl.bind(${builtins.toJSON cfg.key}, hl.dsp.exec_cmd("nerv-menu tape"), { description = "Music: the deck" })'' + "\n";
    };
    environment.systemPackages = [
      (pkgs.makeDesktopItem { name = "nerv-tape"; desktopName = "Tape"; comment = "The music deck of NERV"; exec = "nerv-menu tape open"; icon = "multimedia-audio-player"; categories = [ "AudioVideo" "Audio" "Player" ]; })
    ];
  };
}
