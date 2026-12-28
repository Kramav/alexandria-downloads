# SEELE: a report of what happened on this computer since you last asked, and appointments.
# It works on every NixOS desktop. NERV (nerv.nix) also gives it a key.
#   imports = [ ./seele/seele.nix ];
#   seele.enable = true;
{ config, lib, pkgs, ... }:
let
  inherit (lib) mkOption mkEnableOption mkIf types;
  cfg = config.seele;

  command = pkgs.runCommand "seele" { nativeBuildInputs = [ pkgs.makeWrapper ]; buildInputs = [ pkgs.python3 ]; } ''
    install -Dm755 ${./bin/seele} $out/bin/seele
    patchShebangs $out/bin
    wrapProgram $out/bin/seele --suffix PATH : ${lib.makeBinPath [ config.systemd.package config.nix.package pkgs.libnotify pkgs.pipewire ]}
  '';

  # The logo as a square PNG. "screen": only its shape counts, and SEELE gives it the color.
  logo = pkgs.runCommand "seele-logo.png" {
    nativeBuildInputs = [ pkgs.imagemagick pkgs.librsvg ];
    src = if builtins.isPath cfg.logo then builtins.path { path = cfg.logo; name = "seele-logo-source"; } else cfg.logo;
  } ''
    if grep -aqi '<svg' $src; then rsvg-convert -a -w 1200 -h 1200 $src -o in.png; else cp $src in.png; fi
    size="-background none -alpha set -trim +repage -resize 600x600 -gravity center -extent 600x600"
    ${lib.optionalString (cfg.logoColor == "screen") ''
      if [ "$(magick 'in.png[0]' -format '%[opaque]' info:)" = True ]; then
        echo "seele.logo has no clear background, so it would become a solid square."
        echo "Use a picture with a clear background, or set seele.logoColor = \"own\";"
        exit 1
      fi
      size="$size -channel RGB -evaluate set 100% +channel"
    ''}
    magick 'in.png[0]' $size PNG32:$out
  '';
in
{
  options.seele = {
    enable = mkEnableOption "SEELE, the report of what happened since you last asked";
    key = mkOption { type = types.nullOr types.str; default = "SUPER + S"; description = "Key that opens the report on the NERV desktop. null = no key."; };
    logo = mkOption { type = types.nullOr types.path; default = ./logo.svg; example = lib.literalExpression "./my-seele.svg"; description = "Emblem on the slabs: SVG or PNG. Keep yours outside the seele folder, because an update replaces that folder. null = no emblem."; };
    logoColor = mkOption { type = types.enum [ "screen" "own" ]; default = "screen"; description = "screen = the emblem becomes red like the letters; it needs a clear background. own = it keeps its own colors."; };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [ command ];
    environment.etc = {
      "seele/settings.json".text = builtins.toJSON { inherit (cfg) logoColor; };
      "seele/logo.png" = mkIf (cfg.logo != null) { source = logo; };
      # NERV reads every file in this folder. Without NERV, nobody does.
      "nerv-add/seele.lua" = mkIf (cfg.key != null) {
        text = ''
          hl.bind(${builtins.toJSON cfg.key}, hl.dsp.exec_cmd("kitty --class nerv-float -o background_opacity=0.95 seele window"),
              { description = "SEELE: what happened?" })
        '';
      };
    };
    systemd.user.services = {
      seele-login = {
        description = "SEELE: set the timer for the next appointment";
        wantedBy = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = { Type = "oneshot"; ExecStart = "${command}/bin/seele login"; };
      };
      seele-due = {
        description = "SEELE: show an appointment";
        path = lib.optional config.programs.hyprland.enable config.programs.hyprland.package;
        serviceConfig = { Type = "oneshot"; ExecStart = "${command}/bin/seele due"; };
      };
    };
  };
}
