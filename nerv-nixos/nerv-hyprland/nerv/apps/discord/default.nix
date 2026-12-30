# Discord: the text and the call in a window of NERV. The Discord program itself stays unchanged; this window only reads and drives it through its own local interface.
{ config, lib, pkgs, ... }:

let cfg = config.nerv.discord; in
{
  options.nerv.discord = {
    enable = lib.mkOption { type = lib.types.bool; default = true; description = "The Discord window. It does nothing until you give it the number of your own Discord application (nerv-discord setup)."; };
    key = lib.mkOption { type = lib.types.nullOr lib.types.str; default = "SUPER + D"; description = "Key that opens and closes the Discord window. null = no key."; };
  };
  config = lib.mkIf (config.nerv.enable && cfg.enable) {
    nerv.parts.discord = ./.;
    environment.etc."nerv-add/discord.lua" = lib.mkIf (cfg.key != null) {
      text = ''hl.bind(${builtins.toJSON cfg.key}, hl.dsp.exec_cmd("nerv-menu discord"), { description = "Discord: text and call" })'' + "\n";
    };
    environment.systemPackages = [
      pkgs.libsecret
      (pkgs.writers.writePython3Bin "nerv-discord" { doCheck = false; libraries = [ pkgs.python3Packages.pillow ]; } (builtins.readFile ./nerv-discord.py))
      (pkgs.makeDesktopItem { name = "nerv-discord"; desktopName = "Discord window"; comment = "Text and call of Discord in the NERV style"; exec = "nerv-menu discord open"; icon = "discord"; categories = [ "Network" "Chat" ]; })
    ];
  };
}
