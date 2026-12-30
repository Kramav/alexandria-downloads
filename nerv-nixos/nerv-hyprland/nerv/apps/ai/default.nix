# The AI window: one place to work with an AI helper. You choose the provider: almost any cloud with a chat interface, a program on this computer, or Claude Code.
{ config, lib, pkgs, ... }:

let
  cfg = config.nerv.ai;
  python = pkgs.python3.withPackages (p: [ p.anthropic p.claude-agent-sdk ]);
in
{
  options.nerv.ai = {
    enable = lib.mkOption { type = lib.types.bool; default = true; description = "The AI window. It sends nothing until you add a provider (nerv-ai add) and write to it."; };
    key = lib.mkOption { type = lib.types.nullOr lib.types.str; default = "SUPER + C"; description = "Key that opens and closes the AI window. null = no key."; };
  };
  config = lib.mkIf (config.nerv.enable && cfg.enable) {
    nerv.parts.ai = ./.;
    environment.etc."nerv-add/ai.lua" = lib.mkIf (cfg.key != null) {
      text = ''hl.bind(${builtins.toJSON cfg.key}, hl.dsp.exec_cmd("nerv-menu ai"), { description = "AI window" })'' + "\n";
    };
    environment.systemPackages = [
      pkgs.libsecret
      (pkgs.writeShellScriptBin "nerv-ai" ''PATH="$PATH:${lib.makeBinPath [ pkgs.ripgrep pkgs.bash ]}" exec ${python}/bin/python3 ${./nerv-ai.py} "$@"'')
      (pkgs.makeDesktopItem { name = "nerv-ai"; desktopName = "AI window"; comment = "Work with an AI helper of your choice"; exec = "nerv-menu ai open"; icon = "utilities-terminal"; categories = [ "Utility" ]; })
    ];
  };
}
