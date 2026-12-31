# Scan: a window for nmap. It shows the exact command, runs nothing by itself, and keeps the results on this computer.
{ config, lib, pkgs, ... }:

let cfg = config.nerv.scan; in
{
  options.nerv.scan = {
    enable = lib.mkOption { type = lib.types.bool; default = true; description = "Scan, the window of nmap. It brings nmap with it."; };
    key = lib.mkOption { type = lib.types.nullOr lib.types.str; default = "SUPER + SHIFT + M"; description = "Key that opens and closes Scan. null = no key."; };
  };
  config = lib.mkIf (config.nerv.enable && cfg.enable) {
    nerv.parts.scan = ./.;
    environment.etc."nerv-add/scan.lua" = lib.mkIf (cfg.key != null) {
      text = ''hl.bind(${builtins.toJSON cfg.key}, hl.dsp.exec_cmd("nerv-menu scan"), { description = "Network: Scan (nmap)" })'' + "\n";
    };
    environment.systemPackages = [
      # run0 of systemd asks for the password. pkexec is off in NixOS 26.11.
      (pkgs.writeShellScriptBin "nerv-scan" ''PATH="${lib.makeBinPath [ pkgs.nmap pkgs.iproute2 config.systemd.package pkgs.bash ]}:$PATH" exec ${pkgs.python3}/bin/python3 ${./nerv-scan.py} "$@"'')
      (pkgs.makeDesktopItem { name = "nerv-scan"; desktopName = "Scan"; comment = "Devices and open doors in a network, with nmap"; exec = "nerv-menu scan open"; icon = "network-workgroup"; categories = [ "Network" ]; })
    ];
  };
}
