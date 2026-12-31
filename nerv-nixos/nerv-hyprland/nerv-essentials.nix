# nerv-essentials.nix: programs for daily work, security surveys and care of the computer.
# Place: /etc/nixos/nerv-essentials.nix, beside the folder "nerv", not inside it. An update of NERV never changes this file.
# To leave a program out, put a # in front of its line. To add one, write its name on a new line. Then rebuild.
{ config, lib, pkgs, ... }:

let
  # Is kali.nix in use too? Then it brings some of these programs itself. Each program comes from one file only.
  kali = config.kali.enable or false;
  kaliHas = group: kali && lib.elem group config.kali.toolsets;      # a group of tools in kali.nix, such as "recon"
in
{
  environment.systemPackages = with pkgs; [
    # ===== Only in this file =====
    # --- Daily work ---
    micro            # text editor in the terminal
    gh               # GitHub in the terminal
    shellcheck       # finds mistakes in shell scripts
    claude-code      # AI helper, with its own sign-in (not free software, see below)
    codex            # AI helper, with its own sign-in
    gemini-cli-bin   # AI helper of Google: the command is "gemini". It needs a key; Google ended the sign-in for free and Google One users
    # antigravity-cli  # what Google offers instead, with a sign-in: the command is "agy" (not free software)
    bubblewrap       # locks the commands of codex in; it asks for this program

    # --- Security survey: only on networks and systems that you may test ---
    gitleaks         # passwords and keys left in code
    semgrep          # risky patterns in code
    osv-scanner      # known holes in the parts that a project uses

    # --- Care of the computer ---
    restic           # encrypted backups (makes none until you set it up)
    vulnix           # known holes in the programs of this system
    lynis            # weak settings of this system
  ]
  # ===== In both files: kali.nix brings them if it is in use with that group, else this file =====
  ++ lib.optional (!kali) python3                        # runs Python scripts. The one of kali.nix has more libraries
  ++ lib.optional (!kaliHas "top10") nmap                # devices and open ports on a network
  ++ lib.optional (!kaliHas "recon") zenmap              # the window of nmap
  ++ lib.optional (!kaliHas "sniffing") mitmproxy        # what an app says to a website
  ++ lib.optional (!kaliHas "cloud") trivy               # known holes in containers and whole folders
  ++ lib.optional (!kaliHas "everyday") keepassxc;       # safe for passwords

  # --- Programs that need more than a name in the list ---
  programs.git.enable = true;                    # git itself, the history of your files
  programs.direnv.enable = true;                 # tools per project folder
  programs.wireshark = lib.mkIf (!kali) { enable = true; package = pkgs.wireshark; };      # traffic on a network. In both files, like the list above
  programs.virt-manager.enable = true;           # virtual machines, for suspicious files
  virtualisation.libvirtd.enable = true;         # the part that runs them
  virtualisation.podman.enable = true;           # containers without administrator rights
  services.fwupd.enable = true;                  # updates of the firmware

  # Capture network traffic and manage virtual machines without a password. These rights are strong:
  # a member of "libvirtd" can reach as much as an administrator. Sign out and in again after the first rebuild.
  users.users.${config.nerv.user}.extraGroups = [ "wireshark" "libvirtd" ];

  environment.variables = {
    EDITOR = "micro";                            # programs that open an editor take micro
    # Nothing goes to the internet by itself. These programs would send reports about their use, or look for new versions.
    GH_TELEMETRY = "false";
    GH_NO_UPDATE_NOTIFIER = "1";
    TRIVY_DISABLE_TELEMETRY = "true";
    TRIVY_SKIP_VERSION_CHECK = "true";
    SEMGREP_SEND_METRICS = "off";
    SEMGREP_ENABLE_VERSION_CHECK = "0";
  };
  environment.etc."codex/config.toml".text = "check_for_update_on_startup = false\n";      # new versions come with NixOS
  environment.etc."gemini-cli/settings.json" = {
    mode = "0644";                               # a real file: gemini refuses a link into the store
    text = builtins.toJSON {
      privacy.usageStatisticsEnabled = false; telemetry.enabled = false;
      general = { enableAutoUpdate = false; enableAutoUpdateNotification = false; };
    };
  };
  systemd.timers.fwupd-refresh.enable = false;   # else it asks for new firmware each day. By hand: fwupdmgr refresh, then fwupdmgr update
  nixpkgs.config.allowUnfree = true;             # needed for claude-code
}
