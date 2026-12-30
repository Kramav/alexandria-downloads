# SEELE: a call that says what happened on this computer since you last asked, and appointments.
# It works on every NixOS desktop. NERV (nerv.nix) also gives it a key and tells it when you unlock.
#   imports = [ ./seele/seele.nix ];
#   seele.enable = true;
{ config, lib, pkgs, ... }:
let
  inherit (lib) mkOption mkEnableOption mkIf types;
  cfg = config.seele;

  command = pkgs.runCommand "seele" { nativeBuildInputs = [ pkgs.makeWrapper ]; buildInputs = [ pkgs.python3 ]; } ''
    install -Dm755 ${./bin/seele} $out/bin/seele
    patchShebangs $out/bin
    wrapProgram $out/bin/seele --suffix PATH : ${lib.makeBinPath [ config.systemd.package config.nix.package pkgs.libnotify pkgs.pipewire pkgs.quickshell ]}:$out/bin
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
  # The wide letters on the stones. NixOS has no package for this free font; its license is beside it.
  archivo = pkgs.runCommand "archivo" { } "install -Dm644 ${./font/Archivo.ttf} $out/share/fonts/truetype/Archivo.ttf";
  hyprctl = lib.optional config.programs.hyprland.enable config.programs.hyprland.package;
in
{
  options.seele = {
    enable = mkEnableOption "SEELE, the report of what happened since you last asked";
    key = mkOption { type = types.nullOr types.str; default = "SUPER + S"; description = "Key that answers a call, or makes one, on the NERV desktop. null = no key."; };
    calls = mkOption { type = types.bool; default = true; description = "SEELE may call you by itself after you log in or unlock: at most once a day, and only when something new happened without you."; };
    motion = mkOption { type = types.bool; default = true; description = "false = everything stands on the screen at once. NERV's own setting for motion counts too."; };
    logo = mkOption { type = types.nullOr types.path; default = ./logo.svg; example = lib.literalExpression "./my-seele.svg"; description = "Emblem at the start of a call: SVG or PNG. Keep yours outside the seele folder, because an update replaces that folder. null = no emblem."; };
    logoColor = mkOption { type = types.enum [ "screen" "own" ]; default = "screen"; description = "screen = the emblem becomes red like the letters; it needs a clear background. own = it keeps its own colors."; };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [ command ];
    environment.etc = {
      "seele/settings.json".text = builtins.toJSON { inherit (cfg) logoColor calls motion key; };
      "seele/shell".source = ./shell;
      "seele/logo.png" = mkIf (cfg.logo != null) { source = logo; };
      # NERV reads every file in this folder. Without NERV, nobody does.
      "nerv-add/seele.json".text = builtins.toJSON {
        group = "SEELE"; command = "seele"; nix = "seele."; file = "~/.local/state/seele/settings.json";
        rows = [
          { key = "calls"; name = "Calls by itself"; type = "bool"; start = cfg.calls; text = "SEELE may call after you log in or unlock: at most once a day, and only for something new."; }
          { key = "motion"; name = "Motion"; type = "bool"; start = cfg.motion; text = "No: every call stands on the screen at once."; }
        ];
      };
      "nerv-add/seele.lua" = mkIf (cfg.key != null) {
        text = ''
          hl.bind(${builtins.toJSON cfg.key}, hl.dsp.exec_cmd("seele call"),
              { description = "SEELE: what happened?" })
          hl.layer_rule({ name = "seele-still", match = { namespace = "^seele-(call|ring)$" }, no_anim = true })
        '';
      };
    };
    fonts.packages = [ pkgs.barlow pkgs.ibm-plex pkgs.noto-fonts-cjk-serif archivo ];
    systemd.user.services = {
      seele-login = {
        description = "SEELE: set the timer for the next appointment";
        wantedBy = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = { Type = "oneshot"; ExecStart = "${command}/bin/seele login"; };
      };
      seele-due = {
        description = "SEELE: show an appointment";
        path = hyprctl;
        serviceConfig = { Type = "oneshot"; ExecStart = "${command}/bin/seele due"; };
      };
      seele-check = {
        description = "SEELE: is there a reason to call?";
        wantedBy = [ "graphical-session.target" "nerv-unlocked.target" ];
        after = [ "graphical-session.target" "seele-login.service" ];
        path = hyprctl;
        serviceConfig = { Type = "oneshot"; ExecStart = "${command}/bin/seele check"; };
      };
      seele-ring = {
        description = "SEELE: a call comes in";
        partOf = [ "graphical-session.target" ];
        path = hyprctl;
        serviceConfig.ExecStart = "${command}/bin/seele ring";
      };
    };
  };
}
