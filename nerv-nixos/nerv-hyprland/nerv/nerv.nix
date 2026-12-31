# NERV Command Center: a complete Hyprland desktop in one module.
#
#   imports = [ ./nerv/nerv.nix ];
#   nerv = { enable = true; user = "alice"; };
{ config, lib, pkgs, ... }:

let
  cfg = config.nerv;
  inherit (lib) mkOption mkEnableOption mkIf mkDefault types;
  onOff = b: if b then "on" else "off";
  json = name: value: pkgs.writeText name (builtins.toJSON value);

  # Everyone with a normal account can log in. The owner comes first.
  people = [ cfg.user ] ++ lib.remove cfg.user
    (lib.attrNames (lib.filterAttrs (_: u: u.isNormalUser) config.users.users));

  xkb = config.services.xserver.xkb;
  siteLua = pkgs.writeText "site.lua" ''
    return { layout = ${builtins.toJSON xkb.layout}, variant = ${builtins.toJSON xkb.variant}, options = ${builtins.toJSON xkb.options} }
  '';

  idleConf = pkgs.writeText "hypridle.conf" ''
    general {
      lock_cmd = nerv-lock
      before_sleep_cmd = nerv-lock away
      after_sleep_cmd = hyprctl dispatch 'hl.dsp.dpms({ action = "on" })'
      inhibit_sleep = 3
    }
    listener {
      timeout = ${toString (cfg.lockAfter * 60)}
      on-timeout = nerv-lock away
    }
    listener {
      timeout = ${toString (cfg.lockAfter * 60 + 60)}
      on-timeout = hyprctl dispatch 'hl.dsp.dpms({ action = "off" })'
      on-resume = hyprctl dispatch 'hl.dsp.dpms({ action = "on" })'
    }
    listener {
      timeout = ${toString (cfg.lockAfter * 60 + 600)}
      on-timeout = systemd-ac-power || systemctl suspend
    }
  '';

  # The message panel. Its music box loads the cover of each song from the internet, also when it is closed, so the deck takes its place.
  messages = let all = lib.importJSON ./swaync.json; in all // { widgets = lib.filter (w: !(w == "mpris" && cfg.parts ? tape)) all.widgets; };

  # The two looks, with the colors of nerv.colors on top.
  own = name: lib.importJSON (./themes + "/${name}.json") // cfg.colors.${name};
  # The orange look exists three times, once for each frame color (nerv.frame). In terminals, the frame color is number 4.
  framed = line: own "orange" // { inherit line; term = lib.imap0 (i: c: if i == 4 then line else c) (own "orange").term; };
  themes = lib.mapAttrs (name: json "${name}.json") {
    orange = own "orange";
    orange-halfway = framed "#ff9400";
    orange-amber = framed "#ffb000";
    amber = own "amber";
  };
  themeNames = toString (lib.attrNames themes);
  startTheme = if cfg.look == "orange" && cfg.frame != "orange" then "orange-${cfg.frame}" else cfg.look;

  # The logo as a square PNG. "screen": only its shape counts, and each screen gives it the color.
  logoFile = pkgs.runCommand "nerv-logo.png" {
    nativeBuildInputs = [ pkgs.imagemagick pkgs.librsvg ];
    src = if builtins.isPath cfg.logo then builtins.path { path = cfg.logo; name = "nerv-logo-source"; } else cfg.logo;
  } ''
    if grep -aqi '<svg' $src; then rsvg-convert -a -w 1200 -h 1200 $src -o in.png; else cp $src in.png; fi
    size="-background none -alpha set -trim +repage -resize 600x600 -gravity center -extent 600x600"
    ${lib.optionalString (cfg.logoColor == "screen") ''
      if [ "$(magick 'in.png[0]' -format '%[opaque]' info:)" = True ]; then
        echo "nerv.logo has no clear background, so it would become a solid square."
        echo "Use a picture with a clear background, or set nerv.logoColor = \"own\";"
        exit 1
      fi
      size="$size -channel RGB -evaluate set 100% +channel"
    ''}
    magick 'in.png[0]' $size PNG32:$out
  '';

  # Everything that ends up in /etc/nerv. Both looks are always installed, so a switch needs no rebuild.
  files = pkgs.runCommand "nerv-files" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    mkdir -p $out/look
    cp -r ${./shell} $out/shell
    chmod u+w $out/shell
    mkdir $out/shell/parts
    ${lib.concatStrings (lib.mapAttrsToList (name: part: "cp -r ${part} $out/shell/parts/${name}\n    ") cfg.parts)}
    chmod -R u+w $out/shell/parts
    # Quickshell looks up the files of a part in a list like this one.
    for d in $out/shell/parts/*/; do (cd "$d"; for f in *.qml; do echo "''${f%.qml} 1.0 $f"; done > qmldir); done
    cp ${json "parts.json" (lib.attrNames cfg.parts)} $out/parts.json
    cp -r ${./hypr} $out/hypr
    cp -r ${./waybar} $out/waybar
    cp ${json "swaync.json" messages} $out/swaync.json
    cp ${./options.json} $out/options.json
    mkdir $out/themes
    ${lib.concatStrings (lib.mapAttrsToList (name: file: "cp ${file} $out/themes/${name}.json\n    ") themes)}
    for look in ${themeNames}; do
      python3 ${./themes}/make-look.py $out/themes/$look.json ${./templates} $out/look/$look
    done
    cp ${siteLua} $out/site.lua
    ${lib.optionalString (cfg.logo != null) "cp ${logoFile} $out/logo.png"}
    cp ${idleConf} $out/hypridle.conf
    cp ${json "defaults.json" ({
      inherit (cfg) look frame clock script lines limits dim behind typing logoColor;
      alarms = { inherit (cfg.alarms) services network git; };
      warnings = { inherit (cfg.warnings) firewall; };
      motion = onOff cfg.motion;
      sound = onOff cfg.sound;
      glass = onOff cfg.glass;
    } // lib.listToAttrs (map (row: lib.nameValuePair row.key (lib.getAttrFromPath (wayOf row) cfg)) rows))} $out/defaults.json
  '';

  commands = pkgs.runCommand "nerv-commands" { buildInputs = [ pkgs.python3 pkgs.bash ]; } ''
    install -Dm755 -t $out/bin ${./bin}/*
    patchShebangs $out/bin
  '';

  # Window themes for GTK 3 programs such as Thunar: adw-gtk3 with our colors on top.
  gtkThemes = pkgs.runCommand "nerv-gtk-themes" { } ''
    for look in ${themeNames}; do
      t=$out/share/themes/Nerv-$look
      mkdir -p $t
      cp -rL ${pkgs.adw-gtk3}/share/themes/adw-gtk3-dark/. $t
      chmod -R u+w $t
      sed -i "s/adw-gtk3-dark/Nerv-$look/g" $t/index.theme
      for f in $t/gtk-[34].0/gtk.css $t/gtk-[34].0/gtk-dark.css; do cat ${files}/look/$look/gtk.css >> $f; done
    done
  '';

  fonts = [ pkgs.noto-fonts pkgs.noto-fonts-cjk-serif pkgs.noto-fonts-cjk-sans pkgs.barlow pkgs.ibm-plex pkgs.nerd-fonts.symbols-only ];

  # Boot menu and start-up pictures. They are fixed when the system is built.
  bootArt = pkgs.runCommand "nerv-boot-art" {
    nativeBuildInputs = [ pkgs.python3 pkgs.librsvg pkgs.grub2 ];
    FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.noto-fonts-cjk-serif pkgs.barlow pkgs.ibm-plex ]; };
  } ''
    export HOME=$TMPDIR
    python3 -X utf8 ${./boot}/make-boot.py ${themes.${startTheme}} art ${if cfg.motion then "1" else "0"} ${cfg.script} ${lib.optionalString (cfg.logo != null) "${logoFile} ${cfg.logoColor}"}
    for f in art/*/*.svg; do rsvg-convert "$f" -o "''${f%.svg}.png"; rm "$f"; done
    mkdir -p $out/share/plymouth/themes
    cp -r art/grub $out/grub
    font=$(find -L ${pkgs.ibm-plex} -name 'IBMPlexMono-Regular.*tf' | head -1)
    grub-mkfont -s 24 -n "IBM Plex Mono" -o $out/grub/plex.pf2 "$font"
    theme=$out/share/plymouth/themes/nerv
    cp -r art/plymouth $theme
    printf '%s\n' '[Plymouth Theme]' 'Name=NERV' 'Description=NERV start-up' 'ModuleName=script' "" \
      '[script]' "ImageDir=$theme" "ScriptFile=$theme/nerv.script" > $theme/nerv.plymouth
  '';

  # A program that lives as long as the desktop session, and comes back if it stops.
  helper = description: command: {
    inherit description;
    partOf = [ "nerv-session.target" ];
    after = [ "nerv-session.target" ];
    wantedBy = [ "nerv-session.target" ];
    enableDefaultPath = false;       # use the PATH of the session
    startLimitIntervalSec = 60;
    startLimitBurst = 10;
    serviceConfig = {
      ExecStart = command;
      Restart = "on-failure";
      RestartSec = 1;
      Slice = "session.slice";
    };
  };
  # For bash and zsh: the code of each new terminal window on its strip, and an alert when git fails.
  shellStart = ''
    if [ -n "$KITTY_PID" ] && [ "$KITTY_WINDOW_ID" = 1 ] && [ "$PPID" = "$KITTY_PID" ]; then nerv-code $$; fi
  '' + lib.optionalString cfg.alarms.git ''
    function git {
      command git "$@"
      local code=$? what="git $1"
      case "$1" in -*) what=git ;; esac
      # 128 and 129 are faults of git itself. For the commands below, 1 also means that it did not work.
      case "$code:$1" in
        128:* | 129:* | 1:push | 1:pull | 1:fetch | 1:merge | 1:rebase | 1:clone) (nerv-alert "$code" "$what failed" git "exit code" 4 &) ;;
      esac
      return $code
    }
  '';
  # Limits and times. One file names them all: nerv-ctl, the sensor and the settings page (Super+F2) read the same one.
  rows = lib.concatMap (g: g.rows) (lib.importJSON ./options.json);
  wayOf = row: lib.splitString "." row.key;
  optionOf = row: mkOption {
    type =
      if row.type == "bool" then types.bool
      else if row.type == "list" then types.listOf (types.ints.between 1 100)
      else (if row.off or false then types.nullOr else lib.id) (types.ints.between row.min row.max);
    default = row.start;
    description = "${row.name}: ${row.text} Change it live with nerv-ctl ${row.key}." + lib.optionalString (row.off or false) " null = never.";
  };
  # Yellow and red limit of one MAGI block.
  pair = what: mkOption {
    type = types.addCheck (types.listOf (types.ints.between 1 100)) (l: builtins.length l == 2 && builtins.head l < lib.last l);
    default = [ 75 90 ];
    description = "Yellow and red from this ${what}, in percent.";
  };
  bin = "/run/current-system/sw/bin";
  look = "%h/.local/state/nerv/look";
in
{
  # The names from before 2026-12-29 still work.
  imports = [ ./apps/ai ./apps/discord ./apps/firefox ./apps/launch ./apps/listen ./apps/scan ./apps/tape ./apps/tools ./apps/watch ] ++ map (row: lib.mkAliasOptionModule ([ "nerv" ] ++ row.old) ([ "nerv" ] ++ wayOf row)) (lib.filter (row: row ? old) rows);

  options.nerv = lib.recursiveUpdate (lib.foldl' lib.recursiveUpdate { } (map (row: lib.setAttrByPath (wayOf row) (optionOf row)) rows)) {
    enable = mkEnableOption "the NERV Command Center desktop";
    parts = mkOption { type = types.attrsOf types.path; default = { }; internal = true; description = "Folders with a Main.qml that the wall program loads."; };
    user = mkOption { type = types.str; example = "alice"; description = "Owner of the desktop. This person's look is also used on the login screen."; };
    look = mkOption { type = types.enum [ "orange" "amber" ]; default = "orange"; description = "Starting look. Change it live with nerv-ctl."; };
    frame = mkOption { type = types.enum [ "orange" "halfway" "amber" ]; default = "orange"; description = "Color of the frames in the orange look at the start. Change it live with nerv-ctl."; };
    colors = lib.genAttrs [ "orange" "amber" ] (name: mkOption {
      type = types.attrsOf (types.either (types.strMatching "#[0-9a-fA-F]{6}") (types.listOf (types.strMatching "#[0-9a-fA-F]{6}")));
      default = { };
      example = { line = "#ff5500"; };
      description = "Your own colors for the ${name} look. The names are in themes/${name}.json. An update keeps them.";
    });
    logo = mkOption { type = types.nullOr types.path; default = ./logo.svg; example = lib.literalExpression "./my-logo.svg"; description = "Picture on the boot menu, start-up, login and lock screens: SVG or PNG. Keep yours outside the nerv folder, because an update replaces that folder. null = no logo."; };
    logoColor = mkOption { type = types.enum [ "screen" "own" ]; default = "screen"; description = "screen = the logo takes the color of the screen; it needs a clear background. own = it keeps its own colors."; };
    clock = mkOption { type = types.enum [ "serif" "cells" ]; default = "serif"; description = "Starting clock style. Change it live with nerv-ctl."; };
    script = mkOption { type = types.enum [ "japanese" "chinese" ]; default = "japanese"; description = "The large characters at the start: Japanese, or simplified Chinese. Change it live with nerv-ctl. The boot menu and start-up picture always use this value."; };
    lines = mkOption { type = types.enum [ "auto" "on" "off" ]; default = "auto"; description = "Old-screen lines at the start. auto = only in the amber look. Change it live with nerv-ctl."; };
    motion = mkOption { type = types.bool; default = true; description = "Animations at the start. Change it live with nerv-ctl."; };
    sound = mkOption { type = types.bool; default = false; description = "A sound with each alarm. Change it live with nerv-ctl."; };
    glass = mkOption { type = types.bool; default = true; description = "See-through terminals at the start. Change it live with nerv-ctl."; };
    dim = mkOption { type = types.ints.between 0 100; default = 50; description = "How dark a see-through terminal is, in percent. Change it live with nerv-ctl."; };
    behind = mkOption { type = types.ints.between 0 100; default = 85; description = "Brightness of the wall behind windows, in percent. Change it live with nerv-ctl."; };
    typing = mkOption { type = types.ints.between 0 100; default = 50; description = "The same while you type. As high as \"behind\": the wall never steps back. Change it live with nerv-ctl."; };
    keyPresses = mkOption { type = types.bool; default = true; description = "Show how much you typed on the wall. Counts key presses, never which key."; };
    lockAfter = mkOption { type = types.ints.positive; default = 10; description = "Minutes without input before the screen locks."; };
    startupTheme = mkOption { type = types.bool; default = true; description = "Animated start-up picture (Plymouth)."; };
    bootTheme = mkOption { type = types.bool; default = false; description = "Style the boot menu. Needs GRUB; read the guide first."; };
    alarms = {
      services = mkOption { type = types.bool; default = true; description = "Warning when a service fails."; };
      network = mkOption { type = types.bool; default = true; description = "Warning when the network is lost. Not when you switch it off."; };
      git = mkOption { type = types.bool; default = true; description = "Warning when a git command in a terminal fails."; };
    };
    warnings = {
      firewall = mkOption { type = types.bool; default = true; description = "Yellow when the firewall is off."; };
    };
    limits = {
      memory = pair "memory use";
      graphics = pair "graphics use, or drive use when the graphics chip gives no reading";
      processor = pair "processor use";
      waits = lib.mapAttrs (name: n: mkOption { type = types.ints.between 1 100; default = n; description = "Red also when programs wait for the ${name} for this share of the time, in percent."; }) { memory = 20; drive = 80; processor = 50; };
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.bootTheme -> config.boot.loader.grub.enable;
        message = "nerv.bootTheme styles the GRUB boot menu, but this system does not use GRUB. Set nerv.bootTheme = false, or change to GRUB as the guide explains.";
      }
      {
        assertion = !(config.services.xserver.displayManager.lightdm.enable || config.services.displayManager.sddm.enable || config.services.displayManager.gdm.enable);
        message = "NERV has its own login screen, but this system also starts LightDM, SDDM or GDM. Turn that one off. With kali.nix, set kali.desktop = \"none\".";
      }
      {
        assertion = config.users.users ? ${cfg.user};
        message = "nerv.user is \"${cfg.user}\", but users.users.${cfg.user} does not exist.";
      }
    ];

    # --- Hyprland, login and lock ---
    programs.hyprland.enable = true;
    services.greetd = {
      enable = true;
      settings.default_session.command = "${pkgs.writeShellScript "nerv-login" ''
        export PATH=${bin}:$PATH NERV_USERS=${lib.escapeShellArg (lib.concatStringsSep ":" people)}
        # The login must use the same keyboard as the desktop, or a password comes out wrong.
        export XKB_DEFAULT_LAYOUT=${lib.escapeShellArg xkb.layout} XKB_DEFAULT_VARIANT=${lib.escapeShellArg xkb.variant} XKB_DEFAULT_OPTIONS=${lib.escapeShellArg xkb.options}
        exec nerv-greeter
      ''}";
    };
    # Keep start-up messages off the text login.
    systemd.services.greetd.serviceConfig = { StandardError = "journal"; TTYReset = true; TTYVHangup = true; TTYVTDisallocate = true; };
    security.pam.services.nerv-lock = { };
    security.pam.services.hyprlock = { };
    security.pam.services.greetd.enableGnomeKeyring = true;
    systemd.tmpfiles.rules = [
      "d /var/lib/nerv 0755 ${cfg.user} root -"
      "d /var/cache/tuigreet 0755 greeter greeter -"
    ];

    # Counts key presses for the wall. Only this service may read the keyboard; the desktop gets one number.
    systemd.services.nerv-keys = mkIf cfg.keyPresses {
      description = "NERV key press counter";
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        ExecStart = "${commands}/bin/nerv-keys /run/nerv-keys/count";
        Restart = "on-failure";
        RestartSec = 5;
        DynamicUser = true;
        Group = config.users.users.${cfg.user}.group;
        SupplementaryGroups = [ "input" ];
        RuntimeDirectory = "nerv-keys";
        RuntimeDirectoryMode = "0750";
        UMask = "0027";
        DevicePolicy = "closed";
        DeviceAllow = [ "char-input r" ];
        PrivateNetwork = true;
        RestrictAddressFamilies = "none";
        IPAddressDeny = "any";
        ProtectHome = true;
        ProtectProc = "invisible";
        ProtectClock = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        RestrictNamespaces = true;
        LockPersonality = true;
        CapabilityBoundingSet = "";
        SystemCallArchitectures = "native";
        SystemCallFilter = [ "@system-service" "~@privileged" ];
      };
    };

    # Finds three kinds of trouble in the system log. Only this service may read the log; the desktop gets a short list.
    systemd.services.nerv-watch = {
      description = "NERV watch over the system log";
      wantedBy = [ "multi-user.target" ];
      path = [ config.systemd.package ];
      serviceConfig = {
        ExecStart = "${commands}/bin/nerv-watch /run/nerv-watch/log";
        Restart = "always";
        RestartSec = 5;
        DynamicUser = true;
        Group = config.users.users.${cfg.user}.group;
        SupplementaryGroups = [ "systemd-journal" ];
        RuntimeDirectory = "nerv-watch";
        RuntimeDirectoryMode = "0750";
        UMask = "0027";
        PrivateDevices = true;
        PrivateNetwork = true;
        RestrictAddressFamilies = "AF_UNIX";
        IPAddressDeny = "any";
        ProtectHome = true;
        ProtectProc = "invisible";
        ProtectClock = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictNamespaces = true;
        LockPersonality = true;
        CapabilityBoundingSet = "";
        SystemCallArchitectures = "native";
        SystemCallFilter = [ "@system-service" "~@privileged" ];
      };
    };

    # --- Files, fonts, programs ---
    environment.etc = {
      nerv.source = files;
      "xdg/kitty/kitty.conf".text = ''
        font_family IBM Plex Mono
        font_size 12
        window_padding_width 12 18
        cursor_trail 1
        enable_audio_bell no
        tab_bar_edge top
        tab_bar_style separator
        tab_separator ""
        tab_bar_min_tabs 1
        tab_title_template " KITTY   {title} "
        active_tab_font_style bold
        confirm_os_window_close 0
        shell_integration no-title
        include ''${HOME}/.local/state/nerv/look/kitty.conf
        dynamic_background_opacity yes
        include ''${HOME}/.local/state/nerv/glass.conf
      '';
    };
    # The strip of a terminal shows its code, so the prompt no longer writes "name@computer" over it. The prompt itself keeps both.
    programs.bash.interactiveShellInit = lib.mkAfter ("PS1=\${PS1//'\\[\\e]0;\\u@\\h: \\w\\a\\]'/}\n" + shellStart);
    programs.zsh.interactiveShellInit = shellStart;
    # After you say "power off anyway" in the vote, the owner is not asked for a password again.
    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (/^org\.freedesktop\.login1\.(power-off|reboot|suspend)-ignore-inhibit$/.test(action.id) &&
            subject.user == ${builtins.toJSON cfg.user} && subject.local && subject.active) return polkit.Result.YES;
      });
    '';
    fonts.packages = fonts;
    environment.systemPackages = [ commands gtkThemes ] ++ (with pkgs; [
      quickshell waybar kitty rofi swaynotificationcenter hyprlock hypridle hyprsunset wireplumber
      cage tuigreet cliphist wl-clipboard grimblast satty hyprpicker libnotify dconf xdg-user-dirs xdg-utils glib
      udiskie networkmanagerapplet blueman pavucontrol playerctl brightnessctl nwg-displays btop fastfetch
      file-roller bibata-cursors papirus-icon-theme procps
      (lib.lowPrio python3)      # so a python3 with libraries, as in kali.nix, wins
      sound-theme-freedesktop pipewire
    ]);
    programs.thunar = { enable = true; plugins = with pkgs; [ thunar-volman thunar-archive-plugin ]; };
    services.gvfs.enable = true;
    services.tumbler.enable = true;
    services.udisks2.enable = true;
    services.upower.enable = true;
    services.gnome.gnome-keyring.enable = true;
    services.blueman.enable = mkDefault true;
    hardware.bluetooth.enable = mkDefault true;
    hardware.graphics.enable = true;
    networking.networkmanager.enable = mkDefault true;
    security.polkit.enable = true;
    security.rtkit.enable = mkDefault true;
    services.pipewire = { enable = mkDefault true; pulse.enable = mkDefault true; alsa.enable = mkDefault true; };
    users.users.${cfg.user}.extraGroups = [ "networkmanager" "video" ];
    xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    programs.dconf = {
      enable = true;
      profiles.user.databases = [{
        settings."org/gnome/desktop/interface" = {
          color-scheme = "prefer-dark";
          icon-theme = "Papirus-Dark";
          cursor-theme = "Bibata-Modern-Amber";
          font-name = "Noto Sans 11";
          monospace-font-name = "IBM Plex Mono 11";
        };
      }];
    };

    # --- Session programs ---
    systemd.user.targets.nerv-session = {
      description = "NERV desktop session";
      bindsTo = [ "graphical-session.target" ];
      wants = [ "graphical-session-pre.target" ];
      after = [ "graphical-session-pre.target" ];
    };
    # nerv-lock starts this again at each unlock, for other modules.
    systemd.user.targets.nerv-unlocked.description = "The screen was unlocked";
    systemd.user.services = {
      nerv-wall = helper "NERV wall, alarms, permission questions and key sheet" "${bin}/quickshell -p /etc/nerv/shell/wall.qml";
      nerv-bar = helper "Bar" "${bin}/waybar -c /etc/nerv/waybar/config.json -s ${look}/waybar.css";
      # Programs wake the message service by this exact name, so it keeps it.
      swaync = helper "Messages" "${bin}/swaync -c /etc/nerv/swaync.json -s ${look}/swaync.css";
      nerv-idle = helper "Lock and sleep when idle" "${bin}/hypridle -c /etc/nerv/hypridle.conf";
      nerv-clipboard = helper "Clipboard history" "${bin}/wl-paste --watch cliphist store";
      nerv-usb = helper "USB drives" "${bin}/udiskie --tray";
      nerv-network = helper "Wi-Fi password questions" "${bin}/nm-applet";     # no icon: the bar has its own
      nerv-night = helper "Night light" "${bin}/hyprsunset -t 4000" // { wantedBy = [ ]; };
      nerv-lock = helper "Lock screen" "${bin}/nerv-lock run" // { wantedBy = [ ]; };
      # Only for the first update of a NERV from before 2026-12-29. Its nerv-update restarts this name together with the wall, and
      # restarts nothing when the name is gone. It also ends the old permission window, so that the wall can take over its work.
      nerv-osd = {
        description = "Old volume display: only ends old helpers";
        before = [ "nerv-wall.service" ];
        serviceConfig = { Type = "oneshot"; ExecStart = "-${bin}/systemctl --user stop nerv-permission.service"; };
      };
    };

    # --- Start-up and boot menu ---
    boot.plymouth = mkIf cfg.startupTheme { enable = true; theme = "nerv"; themePackages = [ bootArt ]; };
    boot.kernelParams = mkIf cfg.startupTheme [ "quiet" "splash" ];
    boot.consoleLogLevel = mkIf cfg.startupTheme (mkDefault 3);
    boot.loader.grub = mkIf cfg.bootTheme {
      theme = "${bootArt}/grub";
      splashImage = "${bootArt}/grub/background.png";
      gfxmodeEfi = mkDefault "1920x1080,auto";
      gfxmodeBios = mkDefault "1920x1080,auto";
    };
  };
}
