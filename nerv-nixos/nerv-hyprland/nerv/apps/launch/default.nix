# Launch: your installed Steam games, each in its own shaft. Steam itself stays unchanged and starts the game.
{ config, lib, pkgs, ... }:

let cfg = config.nerv.launch; in
{
  options.nerv.launch = {
    enable = lib.mkOption { type = lib.types.bool; default = true; description = "Launch, the window that starts your Steam games."; };
    key = lib.mkOption { type = lib.types.nullOr lib.types.str; default = "SUPER + G"; description = "Key that opens and closes Launch. null = no key."; };
  };
  config = lib.mkIf (config.nerv.enable && cfg.enable) {
    nerv.parts.launch = ./.;
    environment.etc."nerv-add/launch.lua" = lib.mkIf (cfg.key != null) {
      text = ''hl.bind(${builtins.toJSON cfg.key}, hl.dsp.exec_cmd("nerv-menu launch"), { description = "Games: Launch" })'' + "\n";
    };
    environment.systemPackages = [
      (pkgs.writers.writePython3Bin "nerv-launch" { doCheck = false; } (builtins.readFile ./nerv-launch.py))
      (pkgs.makeDesktopItem { name = "nerv-launch"; desktopName = "Launch"; comment = "Your Steam games"; exec = "nerv-menu launch open"; icon = "applications-games"; categories = [ "Game" ]; })
    ];
  };
}
