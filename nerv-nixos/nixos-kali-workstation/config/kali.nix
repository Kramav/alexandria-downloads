# kali.nix - one file that turns NixOS 26.11 into a Kali-style security workstation.
#
# Use:  1. Put this file next to configuration.nix (usually /etc/nixos/).
#       2. In configuration.nix, add ./kali.nix to `imports`, and add:
#              kali = { enable = true; user = "YOUR-LOGIN-NAME"; };
#       3. sudo nixos-rebuild switch      then log out and back in.
#
# To add a tool:     put its name in the right list in PART 1, then rebuild.
# To remove a tool:  delete its name, then rebuild. Nothing is left behind.
# To undo a rebuild: sudo nixos-rebuild switch --rollback
#
# Use these tools only on systems you own or have written permission to test.

{ config, lib, pkgs, ... }:

let
  cfg = config.kali;

  # ===========================================================================
  # PART 1 - THE TOOLS. This is the part to edit.
  # Each group is a switch: list the groups you want in `kali.toolsets`.
  # ===========================================================================
  toolsets = with pkgs; {

    # Kali's official "top 10". Wireshark is installed in PART 3.
    top10 = [
      aircrack-ng burpsuite john metasploit netexec nmap responder sqlmap
      thc-hydra          # careful: plain `hydra` is NixOS's own build server
    ];

    # Find hosts, names and open services.
    recon = [
      amass arp-scan arping dmitry dnsenum dnsrecon dnsx enum4linux enum4linux-ng
      fierce fping hping httpx ike-scan lbd masscan naabu nbtscan netdiscover netmask
      onesixtyone recon-ng rustscan sherlock smbmap snmpcheck sslscan subfinder
      swaks testssl theharvester thc-ipv6 wafw00f zenmap
    ];

    # Web applications.
    web = [
      arjun cadaver commix dalfox davtest dirb dirbuster feroxbuster ffuf
      gobuster gowitness httrack katana laudanum nikto nuclei
      slowhttptest sqlitebrowser weevely wfuzz whatweb wpscan xsstrike zap
    ];

    # Guess and crack passwords.
    passwords = [
      cewl chntpw crunch fcrackzip hash-identifier hashcat hashcat-utils hashid
      johnny legba maskprocessor medusa ncrack ophcrack pdfcrack rsmangler samdump2
    ];

    # Windows networks and Active Directory.
    windows = [
      adidnsdump azurehound bloodhound-py certipy coercer evil-winrm kerbrute krb5
      ldapdomaindump ldeep mimikatz mitm6 powershell powersploit
      python3Packages.impacket samba smbclient-ng
    ];

    # Exploits, tunnels, and moving around after access.
    exploitation = [
      chisel dbd dns2tcp exe2hex exploitdb gophish iodine ligolo-ng msfpc proxytunnel
      ptunnel pwnat redsocks social-engineer-toolkit socat sshuttle sslh stunnel
      udptunnel unix-privesc-check
    ];

    # Watch and alter traffic.
    sniffing = [
      bettercap dnschef ettercap macchanger mitmproxy netsniff-ng ngrep p0f ssldump sslsplit
      tcpdump tcpflow tcpreplay termshark yersinia
    ];

    # Wi-Fi and Bluetooth. Needs a card that supports monitor mode.
    wireless = [
      airgeddon bluez bully cowpatty crackle hcxdumptool hcxtools iw kismet
      mdk4 pixiewps reaverwps-t6x redfang spooftooph wifite2
    ];

    # Take programs apart.
    reversing = [
      aflplusplus apktool binwalk bytecode-viewer checksec cutter detect-it-easy dex2jar edb
      gdb gef ghidra jadx nasm pwninit radare2 rizin ropgadget upx
    ];

    # Recover and examine evidence.
    forensics = [
      autopsy bulk_extractor chainsaw dc3dd dcfldd ddrescue exiftool foremost guymager
      hashdeep libewf magicrescue pdf-parser pdfid regripper scalpel scrounge-ntfs
      sleuthkit ssdeep steghide testdisk volatility3 yara
    ];

    # Radio, RFID, chips and serial ports.
    hardware = [
      esptool flashrom gqrx hackrf inspectrum mfoc minicom openocd picocom
      proxmark3 rtl_433 rtl-sdr ubertooth urh
    ];

    # Cloud accounts, containers and leaked keys.
    cloud = [
      awscli2 azure-cli pacu peirates prowler s3scanner scoutsuite trivy trufflehog
    ];

    # Hide where you connect from, and clean files before you share them.
    # `tor` and `torsocks` come from PART 3. Only programs you start through
    # Tor are hidden; the rest of the computer is not.
    privacy = [ mat2Fixed nyx onionshare onionshare-gui tor-browser ];

    # Everyday helpers.
    everyday = [
      _7zz axel cifs-utils curl dnsutils dos2unix ethtool expect file flameshot
      freerdp gcc git gnumake inetutils jq keepassxc netcat-openbsd openvpn pipx
      ripgrep rlwrap screen sshpass tmux traceroute tree unar unzip vim vpnc
      wget whois wireguard-tools xxd
    ];
  };

  # The 26.11 channel of 23 Dec 2026 cannot build mat2. This adds the fix that
  # NixOS has already accepted, and does nothing once your channel includes it.
  mat2Fixed =
    let
      fix = "4d2ec1523b058629a2b95fac9468d1218d7f7799.patch";
    in
    pkgs.mat2.overridePythonAttrs (old: {
      patches = old.patches ++ lib.optional
        (!lib.any (p: lib.hasInfix fix (p.name or "")) old.patches)
        (pkgs.fetchpatch {
          url = "https://github.com/jvoisin/mat2/commit/${fix}";
          hash = "sha256-+YXmPvQIazuHIiDIQYYEZTURBJSM6e7zVElFUZT9WOs=";
        });
    });

  # Libraries that `python3` can import. Exploit scripts often need these.
  # (On NixOS `pip install` into the system does not work; use a venv or pipx.)
  pythonLibraries = p: with p; [ beautifulsoup4 pwntools pycryptodome requests scapy ];

  # Tools above whose license is not free software. NixOS refuses them unless
  # they are named here. Add a name here if a rebuild says "unfree license".
  unfreeTools = [ "burpsuite" "volatility3" "wpscan" ];

  # ===========================================================================
  # PART 2 - THE SWITCHES. Set these from configuration.nix, not here.
  # ===========================================================================
  inherit (lib) mkOption mkEnableOption mkIf mkMerge types;

  options.kali = {
    enable = mkEnableOption "the Kali-style security workstation";

    user = mkOption {
      type = types.str;
      example = "alex";
      description = "Login name that gets the tools' device and capture rights.";
    };

    toolsets = mkOption {
      type = types.listOf (types.enum (lib.attrNames toolsets));
      default = lib.attrNames toolsets;
      example = [ "top10" "recon" "web" "everyday" ];
      description = "Tool groups to install. The default is all of them.";
    };

    extraTools = mkOption {
      type = types.listOf types.package;
      default = [ ];
      description = "More packages, if you prefer not to edit PART 1.";
    };

    desktop = mkOption {
      type = types.enum [ "none" "xfce" ];
      default = "none";
      description = "xfce = Kali's default desktop. none = keep the one you have.";
    };

    gpu = mkOption {
      type = types.enum [ "cpu" "intel" "amd" "nvidia" ];
      default = "cpu";
      description = ''
        What hashcat computes on. "cpu" works everywhere. "nvidia" adds nothing
        here: it expects the NVIDIA driver to be set up in configuration.nix.
      '';
    };

    prompt = mkOption {
      type = types.bool;
      default = true;
      description = "Zsh with Kali's two-line prompt for kali.user.";
    };

    containers = mkOption {
      type = types.bool;
      default = true;
      description = "Podman and Distrobox, to run a real Kali beside NixOS.";
    };

    virtualMachines = mkOption {
      type = types.bool;
      default = false;
      description = "KVM and virt-manager, for practice targets.";
    };
  };

  # Kali keeps wordlists in /usr/share/wordlists. PART 3 links these there.
  wordlists = pkgs.wordlists;

  has = name: lib.elem name cfg.toolsets;

in
{
  inherit options;

  # ===========================================================================
  # PART 3 - THE WIRING. What makes the tools work. Rarely needs editing.
  # ===========================================================================
  config = mkIf cfg.enable (mkMerge [

    # --- Tools, licenses, wordlists ------------------------------------------
    {
      environment.systemPackages =
        lib.concatMap (name: toolsets.${name}) cfg.toolsets
        ++ cfg.extraTools
        ++ [ wordlists (pkgs.python3.withPackages pythonLibraries) ];

      nixpkgs.config.allowUnfreePredicate =
        pkg: lib.elem (lib.getName pkg) unfreeTools;

      systemd.tmpfiles.rules = [
        "d  /usr/share           0755 root root -"
        "L+ /usr/share/wordlists -    -    -    - ${wordlists}/share/wordlists"
      ]
      # These packages are files to send to a target, not commands to run.
      ++ lib.optionals (has "windows") [
        "d  /usr/share/windows-resources             0755 root root -"
        "L+ /usr/share/windows-resources/mimikatz    - - - - ${pkgs.mimikatz}/share/windows/mimikatz"
        "L+ /usr/share/windows-resources/powersploit - - - - ${pkgs.powersploit}/share/windows/powersploit"
      ]
      ++ lib.optional (has "web")
        "L+ /usr/share/laudanum - - - - ${pkgs.laudanum}/share/laudanum";
    }

    # --- Rights: capture packets and use USB devices without root -------------
    {
      programs.wireshark = {
        enable = true;
        package = pkgs.wireshark;      # the default is the text-only version
        usbmon.enable = true;
      };

      hardware.rtl-sdr.enable = has "hardware";
      hardware.hackrf.enable = has "hardware";
      hardware.ubertooth.enable = has "hardware";
      hardware.enableRedistributableFirmware = true;   # most Wi-Fi cards

      users.users.${cfg.user}.extraGroups =
        [ "wireshark" "dialout" ]
        ++ lib.optionals (has "hardware") [ "plugdev" config.hardware.ubertooth.group ]
        ++ lib.optionals cfg.virtualMachines [ "libvirtd" ];
    }

    # --- Metasploit database: ready at boot, no `msfdb init` needed -----------
    (mkIf (has "top10") {
      services.postgresql = {
        enable = true;
        ensureDatabases = [ cfg.user ];
        ensureUsers = [ { name = cfg.user; ensureDBOwnership = true; } ];
      };
      # Log in over the local socket as yourself, so there is no password.
      environment.variables.MSF_DATABASE_CONFIG = "${pkgs.writeText "database.yml" ''
        production:
          adapter: postgresql
          database: ${cfg.user}
          username: ${cfg.user}
          host: /run/postgresql
          pool: 5
          timeout: 5
      ''}";
    })

    # --- Run programs and scripts that were not made for NixOS ----------------
    {
      programs.nix-ld = {
        enable = true;                 # downloaded Linux binaries
        libraries = with pkgs; [ curl libpcap libusb1 openssl stdenv.cc.cc zlib ];
      };
      services.envfs.enable = true;    # scripts that start #!/bin/bash
    }

    # --- Network --------------------------------------------------------------
    {
      # The firewall stays on and closed. Open a port only while you need it:
      #   sudo nixos-firewall-tool open tcp 4444      (undo: ... reset)
      networking.firewall.enable = true;

      # Lets you edit /etc/hosts by hand. A rebuild or a reboot resets it;
      # put names you want to keep in `networking.hosts`.
      environment.etc.hosts.mode = "0644";

      programs.proxychains = {
        enable = true;
        package = pkgs.proxychains-ng;
        # Port 1080 is what `ssh -D 1080` and chisel use.
        proxies.tunnel = { enable = true; type = "socks5"; host = "127.0.0.1"; port = 1080; };
      };
    }

    # --- Tor: off until you start it with `sudo systemctl start tor` ----------
    (mkIf (has "privacy") {
      services.tor = {
        enable = true;
        client.enable = true;            # a proxy for this computer only, port 9050
        torsocks.enable = true;
        controlSocket.enable = true;     # for nyx
      };
      systemd.services.tor.wantedBy = lib.mkForce [ ];   # do not start at boot
      users.users.${cfg.user}.extraGroups = [ "tor" ];
    })

    # --- Password cracking on the CPU or GPU (hashcat) ------------------------
    {
      hardware.graphics = {
        enable = true;
        extraPackages =
          {
            cpu = [ pkgs.pocl ];
            intel = [ pkgs.intel-compute-runtime ];
            amd = [ pkgs.rocmPackages.clr.icd ];
            nvidia = [ ];
          }.${cfg.gpu};
      };
    }

    # --- Desktop --------------------------------------------------------------
    (mkIf (cfg.desktop == "xfce") {
      services.xserver.enable = true;
      services.xserver.desktopManager.xfce.enable = true;
      services.xserver.displayManager.lightdm.enable = true;
      networking.networkmanager.enable = true;
      users.users.${cfg.user}.extraGroups = [ "networkmanager" ];
    })

    # --- Shell ----------------------------------------------------------------
    (mkIf cfg.prompt {
      programs.zsh = {
        enable = true;
        # Without this, the first terminal opens on a setup questionnaire.
        shellInit = "zsh-newuser-install() { :; }";
        autosuggestions.enable = true;
        syntaxHighlighting.enable = true;
        promptInit = ''
          PROMPT=$'%F{blue}┌──(%B%F{green}%n@%m%b%F{blue})-[%B%f%~%b%F{blue}]\n└─%B%(#.%F{red}#.%F{blue}$)%b%f '
        '';
      };
      users.users.${cfg.user}.shell = pkgs.zsh;
    })

    # --- A real Kali in a container, for tools NixOS does not have ------------
    (mkIf cfg.containers {
      virtualisation.podman.enable = true;
      environment.systemPackages = [ pkgs.distrobox ];
    })

    # --- Virtual machines for practice targets --------------------------------
    (mkIf cfg.virtualMachines {
      virtualisation.libvirtd.enable = true;
      programs.virt-manager.enable = true;
    })
  ]);
}
