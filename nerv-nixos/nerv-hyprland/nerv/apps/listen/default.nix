# Listen: a window for Wireshark that starts with a question, writes the filters for you, and teaches the real program in 12 lessons.
# It is there when Wireshark is (programs.wireshark.enable, from nerv-essentials.nix, kali.nix or your own configuration).
{ config, lib, pkgs, ... }:

let
  cfg = config.nerv.listen;
  shark = config.programs.wireshark;
in
{
  options.nerv.listen = {
    enable = lib.mkOption { type = lib.types.bool; default = true; description = "Listen, the window of Wireshark with its lessons. Only if programs.wireshark.enable is on."; };
    key = lib.mkOption { type = lib.types.nullOr lib.types.str; default = "SUPER + SHIFT + W"; description = "Key that opens and closes Listen. null = no key."; };
  };
  config = lib.mkIf (config.nerv.enable && cfg.enable && shark.enable) {
    nerv.parts.listen = ./.;
    environment.etc."nerv-add/listen.lua" = lib.mkIf (cfg.key != null) {
      text = ''hl.bind(${builtins.toJSON cfg.key}, hl.dsp.exec_cmd("nerv-menu listen"), { description = "Network: Listen (Wireshark)" })'' + "\n";
    };
    environment.systemPackages = [
      # dumpcap comes from /run/wrappers: only that one may listen without a password.
      (pkgs.writeShellScriptBin "nerv-listen" ''PATH="/run/wrappers/bin:${lib.makeBinPath [ shark.package pkgs.iproute2 config.systemd.package ]}:$PATH" NERV_LISTEN=${./.} exec ${pkgs.python3}/bin/python3 ${./nerv-listen.py} "$@"'')
      (pkgs.makeDesktopItem { name = "nerv-listen"; desktopName = "Listen"; comment = "Who this computer talks to, with Wireshark, and lessons"; exec = "nerv-menu listen open"; icon = "org.wireshark.Wireshark"; categories = [ "Network" ]; })
    ];
  };
}
