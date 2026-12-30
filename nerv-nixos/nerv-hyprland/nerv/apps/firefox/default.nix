# Firefox in the NERV style: one slim row, a tab list, a start page, the private page and the error pages.
# The program itself is the unchanged Firefox of NixOS, so its safety updates arrive as always.
{ config, lib, pkgs, ... }:

let
  cfg = config.nerv.firefox;
  # Firefox runs code only at start and only from its own folder. loader.cfg is that code: it opens /etc/nerv-firefox and catches every fault.
  # "${...}" puts a copy into the Nix store; a plain path would point to a folder that the build cannot see.
  styled = (pkgs.firefox.override { extraPrefsFiles = [ "${./loader.cfg}" ]; }).overrideAttrs (old: {
    buildCommand = old.buildCommand + ''
      echo 'pref("general.config.sandbox_enabled", false);' > $out/lib/firefox/defaults/pref/nerv.js
    '';
  });
  site = lib.types.submodule {
    options = {
      name = lib.mkOption { type = lib.types.str; example = "Mail"; description = "Short name in the cell."; };
      url = lib.mkOption { type = lib.types.strMatching "https?://.+"; example = "https://mail.example.com/"; description = "Address."; };
    };
  };
in
{
  options.nerv.firefox = {
    enable = lib.mkOption { type = lib.types.bool; default = true; description = "Firefox in the NERV style. false = the plain Firefox."; };
    watch = lib.mkOption { type = lib.types.bool; default = true; description = "Our bar over a film or a stream in full screen. false = only the buttons of the site."; };
    sites = lib.mkOption {
      type = lib.types.addCheck (lib.types.listOf site) (l: builtins.length l <= 7);
      default = [ ];
      example = lib.literalExpression ''[ { name = "Mail"; url = "https://mail.example.com/"; } ]'';
      description = "Up to seven sites for the start page. Empty = the sites that you visit most.";
    };
  };

  config = lib.mkIf config.nerv.enable {
    programs.firefox = { enable = true; package = lib.mkIf cfg.enable (lib.mkDefault styled); };
    environment.etc."nerv-firefox".source = pkgs.runCommand "nerv-firefox" { nativeBuildInputs = [ pkgs.nodejs-slim ]; } ''
      cp -r ${./.} $out
      chmod -R u+w $out
      rm $out/default.nix
      cp ${pkgs.writeText "sites.json" (builtins.toJSON cfg.sites)} $out/sites.json
      echo 'export const WATCH = ${lib.boolToString cfg.watch};' > $out/options.sys.mjs
      # A typing mistake in the code stops the build, not your Firefox.
      for f in $out/*.mjs; do node --check $f; done
      for f in $out/start.js $out/nerv.js; do node --check $f; done
      cp $out/loader.cfg loader.js; node --check loader.js
    '';
  };
}
