# Watch: films from your disk in the NERV style. The engine is the unchanged mpv of NixOS; watch.lua draws on top of the film.
# Streams play in Firefox. Their bar is NervWatch.sys.mjs in ../firefox.
{ config, lib, pkgs, ... }:

let
  cfg = config.nerv.watch;
  types = [
    "video/mp4" "video/matroska" "video/x-matroska" "video/x-ms-asf" "video/webm" "video/quicktime" "video/x-msvideo" "video/vnd.avi" "video/mpeg" "video/mp2t" "video/ogg"
    "video/x-flv" "video/x-ms-wmv" "video/3gpp" "video/x-m4v" "video/x-theora+ogg" "video/x-ogm+ogg" "video/dv" "video/vnd.mpegurl"
  ];
  mpv = pkgs.mpv.override { scripts = [ pkgs.mpvScripts.mpris ]; };       # so that the music keys and Tape can drive it
  command = pkgs.writeShellScriptBin "nerv-film" ''
    # nerv-film FILE...: play films. Your own mpv settings for this window: ~/.config/nerv/watch.conf
    own="''${XDG_CONFIG_HOME:-$HOME/.config}/nerv/watch.conf"
    if [ -f "$own" ]; then set -- "--include=$own" "$@"; fi
    exec ${mpv}/bin/mpv --config-dir=/etc/nerv-watch "$@"
  '';
in
{
  options.nerv.watch = {
    enable = lib.mkOption { type = lib.types.bool; default = true; description = "The film player Watch."; };
    resume = lib.mkOption { type = lib.types.bool; default = false; description = "Go on where you stopped. mpv then writes the place of each film to ~/.local/state/nerv/watch."; };
  };
  config = lib.mkIf (config.nerv.enable && cfg.enable) {
    environment.etc."nerv-watch".source = pkgs.runCommand "nerv-watch" { nativeBuildInputs = [ pkgs.luajit ]; } ''
      mkdir $out
      cp ${./watch.lua} $out/watch.lua
      # A typing mistake in the code stops the build, not your film.
      luajit -bl $out/watch.lua > /dev/null
      { cat ${./mpv.conf}; ${lib.optionalString cfg.resume "echo save-position-on-quit=yes;"} echo 'watch-later-dir=~/.local/state/nerv/watch'; } > $out/mpv.conf
    '';
    environment.systemPackages = [
      command
      (pkgs.makeDesktopItem {
        name = "nerv-watch"; desktopName = "Watch"; genericName = "Film player"; comment = "Films in the NERV style";
        exec = "nerv-film %U"; icon = "multimedia-video-player"; categories = [ "AudioVideo" "Video" "Player" ]; mimeTypes = types;
        startupWMClass = "nerv-watch";
      })
    ];
    # A double click on a film opens Watch. Your own choice in the files window wins.
    xdg.mime.defaultApplications = lib.genAttrs types (_: lib.mkDefault "nerv-watch.desktop");
  };
}
