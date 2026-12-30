# Colors for the programs that you already use. Nothing here installs a program or changes your own settings; your settings always win.
# The files follow "nerv-ctl look" and "frame". They are filled from ../../templates.
{ config, lib, pkgs, ... }:

let
  cfg = config.nerv.tools;
  all = config.environment.etc.nerv.source;
  now = "$HOME/.local/state/nerv/look";
  on = text: lib.mkOption { type = lib.types.bool; default = true; description = text; };

  # btop writes its settings file by itself, so NERV gives it one of its own. Your changes in btop stay there.
  btop = pkgs.symlinkJoin {
    name = "nerv-btop"; paths = [ pkgs.btop ];
    postBuild = ''
      rm $out/bin/btop
      cat > $out/bin/btop <<'END'
      #!${pkgs.runtimeShell}
      mine="''${XDG_STATE_HOME:-$HOME/.local/state}/nerv"
      if [ -d "$mine/look/" ]; then
        if [ ! -e "$mine/btop.conf" ]; then
          { grep -v '^ *color_theme' "''${XDG_CONFIG_HOME:-$HOME/.config}/btop/btop.conf" 2>/dev/null; echo 'color_theme = "nerv"'; } > "$mine/btop.conf"
        fi
        set -- --themes-dir "$mine/look/" --config "$mine/btop.conf" "$@"
      fi
      exec ${pkgs.btop}/bin/btop "$@"
      END
      chmod +x $out/bin/btop
    '';
  };

  # Is this program installed? NERV puts nothing in your home folder for a program that you do not have.
  has = name: lib.any (p: lib.getName p == name) config.environment.systemPackages;
  home = config.users.users.${config.nerv.user}.home;
  link = path: file: "L %h/${path} - - - - %h/.local/state/nerv/look/${file}";      # only if nothing is there yet

  # Wireshark reads its general files from one folder. This is the same folder with our colors of packets and texts.
  sharkData = pkgs.runCommand "nerv-wireshark-data" { } ''
    mkdir $out; ln -s ${config.programs.wireshark.package}/share/wireshark/* $out/; rm -f $out/colorfilters $out/preferences
    ln -s ${home}/.local/state/nerv/look/wireshark/{colorfilters,preferences} $out/
  '';
  # A program with all its installed parts, such as the manual.
  whole = p: { paths = map (o: p.${o}) (p.meta.outputsToInstall or [ "out" ]); meta = removeAttrs p.meta [ "outputsToInstall" ]; };
  # These two change the programs only if you install them.
  overlay = final: prev:
    lib.optionalAttrs cfg.micro {
      micro = pkgs.symlinkJoin {
        inherit (prev.micro) pname version; inherit (whole prev.micro) paths meta;
        postBuild = ''
          rm $out/bin/micro
          cat > $out/bin/micro <<'END'
          #!${pkgs.runtimeShell}
          mine="''${MICRO_CONFIG_HOME:-''${XDG_CONFIG_HOME:-$HOME/.config}/micro}"
          # A color scheme of your own wins.
          if [ -e "$mine/colorschemes/nerv.micro" ] && ! grep -qs '"colorscheme"' "$mine/settings.json"; then set -- -colorscheme nerv "$@"; fi
          MICRO_TRUECOLOR=1 exec ${prev.micro}/bin/micro "$@"
          END
          chmod +x $out/bin/micro
        '';
      };
    } // lib.optionalAttrs cfg.mitmproxy {
      mitmproxy = pkgs.symlinkJoin {
        inherit (prev.mitmproxy) pname version; inherit (whole prev.mitmproxy) paths meta;
        postBuild = ''
          rm $out/bin/mitmproxy
          # One more palette before the program starts. The build stops if the start file looks different one day.
          grep -q '^from mitmproxy.tools.main import mitmproxy$' ${prev.mitmproxy}/bin/.mitmproxy-wrapped
          sed 's|^from mitmproxy.tools.main import mitmproxy$|exec(open("${./mitmproxy-colors.py}").read())\n&|' ${prev.mitmproxy}/bin/.mitmproxy-wrapped > $out/bin/mitmproxy
          chmod +x $out/bin/mitmproxy
        '';
      };
    };

  looks = { orange = "NERV orange"; orange-halfway = "NERV orange, halfway frames"; orange-amber = "NERV orange, amber frames"; amber = "NERV amber"; };
  manifest = pkgs.writeText "package.json" (builtins.toJSON {
    name = "nerv-look"; displayName = "NERV look"; description = "The colors of the NERV desktop"; version = "1.0.0"; publisher = "nerv";
    engines.vscode = "^1.70.0"; categories = [ "Themes" ];
    contributes.themes = lib.mapAttrsToList (id: label: { inherit label; uiTheme = "vs-dark"; path = "./themes/${id}.json"; }) looks;
  });
  source = pkgs.runCommand "nerv-look-source" { } ''
    mkdir -p $out/themes; cp ${manifest} $out/package.json
    ${lib.concatMapStrings (id: "cp ${all}/look/${id}/vscode.json $out/themes/${id}.json\n    ") (lib.attrNames looks)}
  '';
  extension = pkgs.runCommand "nerv-look-extension" {
    version = "1.0.0";
    passthru = { vscodeExtPublisher = "nerv"; vscodeExtName = "nerv-look"; vscodeExtUniqueId = "nerv.nerv-look"; };
  } "mkdir -p $out/share/vscode/extensions; cp -r ${source} $out/share/vscode/extensions/nerv.nerv-look";
  # The same as one file, for a VS Code that NixOS does not set up.
  vsix = pkgs.runCommand "nerv-look.vsix" { nativeBuildInputs = [ pkgs.zip ]; } ''
    mkdir extension; cp -r ${source}/* extension/; chmod -R u+w extension
    cat > extension.vsixmanifest <<'END'
    <?xml version="1.0" encoding="utf-8"?><PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011"><Metadata><Identity Language="en-US" Id="nerv-look" Version="1.0.0" Publisher="nerv"/><DisplayName>NERV look</DisplayName><Description xml:space="preserve">The colors of the NERV desktop</Description><Categories>Themes</Categories></Metadata><Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation><Dependencies/><Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/></Assets></PackageManifest>
    END
    sed -i 's/^ *//' extension.vsixmanifest
    printf '%s' '<?xml version="1.0" encoding="utf-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension=".json" ContentType="application/json"/><Default Extension=".vsixmanifest" ContentType="text/xml"/></Types>' > '[Content_Types].xml'
    zip -qrX $out extension extension.vsixmanifest '[Content_Types].xml'
  '';

  obsidian = pkgs.writeShellScriptBin "nerv-obsidian" ''
    # nerv-obsidian FOLDER: copy the NERV theme into this folder of notes. Run it again after a change of the look.
    if [ ! -d "$1/.obsidian" ]; then echo "Name a folder of notes that Obsidian has opened before, for example: nerv-obsidian ~/Notes"; exit 1; fi
    to="$1/.obsidian/themes/NERV"
    mkdir -p "$to" && install -m644 "${now}/obsidian.css" "$to/theme.css" &&
      echo '{ "name": "NERV", "version": "1.0.0", "minAppVersion": "1.0.0", "author": "NERV desktop" }' > "$to/manifest.json" &&
      echo "Written: $to. Now open Settings, Appearance in Obsidian and choose the theme NERV."
  '';
in
{
  options.nerv.tools = {
    btop = on "Colors for btop, the system monitor.";
    yazi = on "Colors for the file manager yazi. Only while you have no folder ~/.config/yazi of your own.";
    lazygit = on "Colors for lazygit. Your own settings are read after ours.";
    neovim = on "The color scheme nerv for Neovim. A color scheme in your own settings wins.";
    vscode = on "Color themes for VS Code and VSCodium. Choose one there with Ctrl+K, Ctrl+T.";
    obsidian = on "The command nerv-obsidian, which puts a theme into a folder of notes.";
    gnome = on "Colors for newer GNOME programs (GTK 4). Makes the link ~/.config/gtk-4.0/gtk.css if there is no such file.";
    micro = on "The color scheme nerv for the editor micro. A color scheme in your own settings wins.";
    mitmproxy = on "The palette nerv for mitmproxy. A palette in your own settings wins.";
    wireshark = on "Colors of packets and texts in Wireshark (programs.wireshark.enable). Your own color rules win.";
    keepassxc = on "KeePassXC takes the colors of the desktop. Writes ~/.config/keepassxc/keepassxc.ini if there is no such file.";
    claude = on "The theme NERV for Claude Code, as a link in ~/.claude/themes. Choose it once there with /theme.";
    codex = on "The theme nerv for Codex, as a link in ~/.codex/themes. A theme in your own settings wins.";
    gemini = on "The theme NERV for Gemini CLI, as the default of the system. A theme in your own settings wins.";
    git = on "Colors for git and gh, and one quiet line for direnv.";
    qt = on "Qt programs take the colors of the window theme.";
  };
  config = lib.mkIf config.nerv.enable (lib.mkMerge [
    (lib.mkIf cfg.btop { environment.systemPackages = [ (lib.hiPrio btop) ]; })
    (lib.mkIf cfg.yazi {
      environment.extraInit = ''if [ -z "$YAZI_CONFIG_HOME" ] && [ ! -e "''${XDG_CONFIG_HOME:-$HOME/.config}/yazi" ]; then export YAZI_CONFIG_HOME="${now}/yazi"; fi'' + "\n";
    })
    (lib.mkIf cfg.lazygit {
      # The last file wins. A file that is not there would stop lazygit, so it is named only when it exists.
      environment.extraInit = ''
        if [ -z "$LG_CONFIG_FILE" ]; then
          LG_CONFIG_FILE="${now}/lazygit.yml"
          if [ -e "''${XDG_CONFIG_HOME:-$HOME/.config}/lazygit/config.yml" ]; then LG_CONFIG_FILE="$LG_CONFIG_FILE,''${XDG_CONFIG_HOME:-$HOME/.config}/lazygit/config.yml"; fi
          export LG_CONFIG_FILE
        fi
      '';
    })
    (lib.mkIf cfg.neovim {
      environment.etc."xdg/nvim/colors/nerv.lua".source = ./nvim-colors.lua;
      environment.etc."xdg/nvim/sysinit.vim".text = lib.mkBefore "silent! colorscheme nerv\n";
    })
    (lib.mkIf cfg.vscode {
      environment.etc."nerv-look.vsix".source = vsix;
      programs.vscode.extensions = [ extension ];
    })
    (lib.mkIf cfg.obsidian { environment.systemPackages = [ obsidian ]; })
    (lib.mkIf cfg.gnome { systemd.user.tmpfiles.users.${config.nerv.user}.rules = [ "L %h/.config/gtk-4.0/gtk.css - - - - %h/.local/state/nerv/look/gtk4.css" ]; })
    { nixpkgs.overlays = [ overlay ]; }
    { systemd.user.tmpfiles.users.${config.nerv.user}.rules = lib.optionals (cfg.micro && has "micro") [ (link ".config/micro/colorschemes/nerv.micro" "micro/nerv.micro") ]; }
    { systemd.user.tmpfiles.users.${config.nerv.user}.rules = lib.optionals (cfg.claude && has "claude-code") [ (link ".claude/themes/nerv.json" "claude.json") ]; }
    (lib.mkIf cfg.codex {
      systemd.user.tmpfiles.users.${config.nerv.user}.rules = lib.optionals (has "codex") [ (link ".codex/themes/nerv.tmTheme" "codex.tmTheme") ];
      environment.etc."codex/config.toml".text = "tui.theme = \"nerv\"\n";
    })
    { systemd.user.tmpfiles.users.${config.nerv.user}.rules = lib.optionals (cfg.keepassxc && has "keepassxc") [ "f %h/.config/keepassxc/keepassxc.ini 0600 - - - [GUI]\\nApplicationTheme=classic\\n" ]; }
    (lib.mkIf (cfg.wireshark && config.programs.wireshark.enable) { environment.sessionVariables.WIRESHARK_DATA_DIR = "${sharkData}"; })
    # The lowest of the settings of Gemini CLI. It refuses links into the store, so this is a real file (mode), with the look of configuration.nix.
    (lib.mkIf cfg.gemini { environment.etc."gemini-cli/system-defaults.json" = { source = "${all}/look/${config.nerv.look}/gemini.json"; mode = "0644"; }; })
    (lib.mkIf cfg.git {
      # Names, not numbers: they mean the colors of the terminal, so they follow the look. blue is our orange there.
      programs.git.config.color = {
        diff = { meta = "blue bold"; frag = "cyan"; func = "yellow"; old = "red"; new = "green"; whitespace = "black red"; };
        status = { header = "brightblack"; branch = "yellow bold"; added = "green"; changed = "yellow"; untracked = "red"; };
        branch = { current = "yellow bold"; local = "blue"; remote = "cyan"; };
        decorate = { HEAD = "yellow bold"; branch = "blue"; remoteBranch = "cyan"; tag = "green"; };
      };
      environment.variables.GH_ACCESSIBLE_COLORS = lib.mkDefault "1";      # gh then uses the colors of the terminal too
      programs.direnv.settings.global.log_format = lib.mkDefault (builtins.fromJSON ''"\u001b[34mdirenv\u001b[90m  %s\u001b[0m"'');
    })
    (lib.mkIf cfg.qt {
      environment.variables.QT_QPA_PLATFORMTHEME = lib.mkDefault "gtk3";
      # Without this list of settings, a Qt program cannot ask which window theme is on, and stays white.
      environment.extraInit = "export XDG_DATA_DIRS=\"$XDG_DATA_DIRS:${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}\"\n";
      # The wall and the lock draw everything themselves. They start quicker without it.
      systemd.user.services.nerv-wall.serviceConfig.UnsetEnvironment = "QT_QPA_PLATFORMTHEME";
      systemd.user.services.nerv-lock.serviceConfig.UnsetEnvironment = "QT_QPA_PLATFORMTHEME";
    })
  ]);
}
