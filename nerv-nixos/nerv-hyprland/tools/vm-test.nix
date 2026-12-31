# Boot the desktop in virtual machines and test it. Needs KVM (hardware virtualization).
#   nix-build tools/vm-test.nix -A desktop          one test
#   nix-build tools/vm-test.nix -j 4                all tests
# The test "together" also needs kali.nix. It is found in both places where these files live.
{
  nixpkgs ? <nixpkgs>,
  kali ?
    if builtins.pathExists ../../nixos-kali-workstation then
      ../../nixos-kali-workstation
    else
      ../../../privacy-and-security/nixos-kali-workstation,
}:
let
  pkgs = import nixpkgs { };
  # A plain virtio card is quicker, but only virtio-vga can show a boot menu.
  base = screen "virtio-gpu-pci";
  screen = card: x: y: { lib, ... }: {
    imports = [ ../nerv/nerv.nix ];
    nerv = { enable = true; user = "alice"; };
    users.users.alice = { isNormalUser = true; password = "tokyo3"; };
    environment.etc."test-desktop.sh".source = ./test-desktop.sh;
    virtualisation = {
      memorySize = 3072;
      cores = 4;
      diskSize = 4096;
      qemu.options = [ "-vga none" "-device ${card},xres=${toString x},yres=${toString y}" ];
    };
  };
  test = name: script: modules: pkgs.testers.runNixOSTest {
    name = "nerv-${name}";
    skipTypeCheck = true;
    node.pkgsReadOnly = false;   # kali.nix sets which non-free programs are allowed
    extraPythonPackages = p: [ p.pillow ];   # names.py measures pictures
    skipLint = true;             # the helper file has parts that some tests do not use
    nodes.machine = { imports = modules; };
    testScript = builtins.readFile ./common.py + builtins.readFile ./names.py + builtins.readFile script;
  };
  # Films from the disk, and a stream in Firefox.
  watch = half: test "watch-${half}" (builtins.toFile "watch.py" ("HALF = \"${half}\"\n" + builtins.readFile ./watch.py)) [
    (base 1920 1080)
    ({ pkgs, ... }: {
      environment.systemPackages = [ pkgs.ffmpeg-headless ];
      environment.etc."drive-firefox.py".source = ./drive-firefox.py;
      environment.etc."film-site.py".source = ./film-site.py;
      networking.hosts."127.0.0.1" = [ "films.example.com" ];
      boot.kernel.sysctl."net.ipv4.ip_unprivileged_port_start" = 80;
      virtualisation.qemu.options = [ "-device virtio-mouse-pci" "-audiodev none,id=quiet" "-device intel-hda" "-device hda-duplex,audiodev=quiet" ];
    })
  ];
  # The music deck, with a real sound card, a real player and a pretend one.
  tape = half: test "tape-${half}" (builtins.toFile "tape.py" ("HALF = \"${half}\"\n" + builtins.readFile ./tape.py)) [
    (base 1920 1080)
    ({ pkgs, ... }: {
      environment.systemPackages = [
        (pkgs.mpv.override { scripts = [ pkgs.mpvScripts.mpris ]; })
        pkgs.ffmpeg-headless
        (pkgs.writeShellScriptBin "pretend-radio" ''
          export GI_TYPELIB_PATH=${pkgs.glib.out}/lib/girepository-1.0:${pkgs.gobject-introspection}/lib/girepository-1.0
          exec ${pkgs.python3.withPackages (p: [ p.pygobject3 ])}/bin/python3 ${./pretend-radio.py} "$@"
        '')
      ];
      virtualisation.qemu.options = [ "-audiodev none,id=quiet" "-device intel-hda" "-device hda-duplex,audiodev=quiet" ];
      # Linux ends a real-time sound thread that gets no pause. In a slow machine without a real sound card, that hits the player.
      security.rtkit.enable = false;
    })
  ];
in
{
  desktop = test "desktop" ./desktop.py [ (base 1920 1080) { users.users.alice.extraGroups = [ "wheel" ]; } ];
  codes = test "codes" ./codes.py [
    (base 1920 1080)
    ({ pkgs, ... }: { environment.systemPackages = [ pkgs.git ]; })
  ];
  alarms = test "alarms" ./alarms.py [ (base 1920 1080) ];
  faults = test "faults" ./faults.py [ (base 1920 1080) ];
  # A slow USB drive: 8 MB a second.
  vote = test "vote" ./vote.py [
    (base 1920 1080)
    {
      virtualisation.qemu.options = [
        "-device qemu-xhci"
        "-drive file=stick.img,format=raw,if=none,id=stick,cache=none,aio=threads,throttling.bps-write=8000000"
        "-device usb-storage,drive=stick,removable=on"
      ];
    }
  ];
  guard = test "guard" ./guard.py [ (base 1920 1080) { services.xserver.xkb.layout = "de"; } ];
  # Firefox, driven through its own test interface and with real keys.
  firefox = test "firefox" ./firefox.py [
    (base 1920 1080)
    ({ pkgs, ... }: {
      environment.systemPackages = [ pkgs.openssl pkgs.python3 ];
      virtualisation.qemu.options = [ "-device virtio-mouse-pci" ];     # a mouse that moves by steps, as a real one
      environment.etc."drive-firefox.py".source = ./drive-firefox.py;
      networking.hosts."127.0.0.1" = [ "mail.example.com" "code.example.org" "wiki.example.net" ];
      boot.kernel.sysctl."net.ipv4.ip_unprivileged_port_start" = 80;
    })
  ];
  # Two halves that can run at the same time.
  tape = tape "deck";
  tape-wall = tape "wall";
  # The Discord window, with a pretend Discord that also answers for discord.com inside the machine.
  discord = test "discord" ./discord.py [
    (base 1920 1080)
    ({ pkgs, ... }:
      let
        cert = pkgs.runCommand "cert" { nativeBuildInputs = [ pkgs.openssl ]; } ''
          mkdir $out; cd $out
          openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=discord.com -addext "subjectAltName=DNS:discord.com,DNS:cdn.discordapp.com,DNS:films.example.com" -keyout key -out crt
          cat key crt > both
        '';
      in
      {
        security.pki.certificateFiles = [ "${cert}/crt" ];
        networking.hosts."127.0.0.1" = [ "discord.com" "cdn.discordapp.com" "films.example.com" ];
        boot.kernel.sysctl."net.ipv4.ip_unprivileged_port_start" = 80;
        environment.systemPackages = [ pkgs.python3 (pkgs.writeShellScriptBin "pretend-discord" "exec ${pkgs.python3.withPackages (p: [ p.pillow ])}/bin/python3 ${./pretend-discord.py} ${cert}/both") ];
      })
  ];
  # The AI window, with pretend providers inside the machine. The helper itself has a quicker test: ai-bench.py.
  ai = test "ai" ./ai.py [
    (base 1920 1080)
    ({ pkgs, ... }: { environment.systemPackages = [ pkgs.python3 (pkgs.writeShellScriptBin "pretend-ai" "exec ${pkgs.python3}/bin/python3 ${./pretend-ai.py} /tmp/ai-said") ]; })
  ];
  # The list of programs beside the desktop.
  essentials = test "essentials" ./essentials.py [
    (base 1920 1080)
    ../nerv-essentials.nix
    ({ lib, ... }: { environment.etc."essentials-count".text = toString (lib.length ((import ../nerv-essentials.nix { inherit lib; config.nerv.user = "alice"; pkgs = lib.genAttrs [ "micro" "gh" "python3" "shellcheck" "claude-code" "codex" "bubblewrap" "gemini-cli-bin" "nmap" "zenmap" "mitmproxy" "gitleaks" "semgrep" "osv-scanner" "trivy" "restic" "keepassxc" "vulnix" "lynis" "wireshark" ] (x: x); }).environment.systemPackages)); })
  ];
  # The colors of those programs, with pictures.
  styles = test "styles" ./styles.py [
    (base 1920 1080)
    ../nerv-essentials.nix
    ({ pkgs, ... }: { environment.systemPackages = [ pkgs.dnsutils (pkgs.writeShellScriptBin "pretend-ai" "exec ${pkgs.python3}/bin/python3 ${./pretend-ai.py} /tmp/ai-said") ]; })
  ];
  # Scan, with nmap, and Listen, with Wireshark, each with small servers inside the machine.
  scan = test "scan" ./scan.py [ (base 1920 1080) ({ pkgs, ... }: { users.users.alice.extraGroups = [ "wheel" ]; environment.systemPackages = [ pkgs.python3 ]; }) ];
  listen = test "listen" ./listen.py [
    (base 1920 1080)
    ({ pkgs, ... }: { programs.wireshark = { enable = true; package = pkgs.wireshark; }; users.users.alice.extraGroups = [ "wheel" "wireshark" ]; environment.systemPackages = [ pkgs.python3 pkgs.curl ]; })
  ];
  # Launch, with a pretend Steam that needs a moment and then shows a window.
  launch = test "launch" ./launch.py [
    (base 1920 1080)
    ({ pkgs, ... }: {
      environment.systemPackages = [ (pkgs.writeShellScriptBin "steam" ''
        echo "$@" >> /tmp/steam-said
        app="''${@: -1}"; app="''${app##*/}"
        sleep 7
        SteamAppId=$app kitty --class "game-$app" sh -c 'echo THE GAME; sleep 999'
      '') ];
    })
  ];
  # Color files for other programs, beside the programs themselves.
  colors = test "colors" ./colors.py [
    (base 1920 1080)
    ({ pkgs, ... }: {
      environment.systemPackages = with pkgs; [ yazi lazygit neovim git gnome-text-editor qpwgraph ];
      programs.vscode = { enable = true; package = pkgs.vscodium; };
    })
  ];
  watch-files = watch "files";
  watch-stream = watch "stream";
  f3 = test "f3" ./f3.py [ (base 1920 1080) ];
  large = test "large" ./size.py [ (base 2560 1440) ];
  tall = test "tall" ./size.py [ (base 1080 1920) { nerv.logo = null; } ];
  # nerv.nix and kali.nix on one computer. One tool group only, to keep the download small.
  together = test "together" ./together.py [
    (base 1920 1080)
    (kali + "/config/kali.nix")
    {
      kali = { enable = true; user = "alice"; desktop = "none"; toolsets = [ "top10" ]; };
      environment.etc."test-system.sh".source = kali + "/tools/test-system.sh";
    }
  ];
  boot = test "boot" ./boot.py [
    (screen "virtio-vga" 1920 1080)
    ({ lib, pkgs, ... }: {
      environment.systemPackages = [ pkgs.cryptsetup ];
      nerv.bootTheme = true;
      boot.loader.grub.enable = true;
      boot.loader.timeout = 6;
      boot.initrd.kernelModules = [ "virtio_gpu" ];                     # only the virtual screen needs this
      boot.kernelParams = [ "plymouth.ignore-serial-consoles" ];        # the test machine has a serial console
      virtualisation = {
        useBootLoader = true;
        mountHostNixStore = true;
        emptyDiskImages = [ 512 ];
      };
      specialisation.locked-disk.configuration = {
        boot.initrd.luks.devices = lib.mkVMOverride { cryptroot.device = "/dev/vdb"; };
        virtualisation.rootDevice = "/dev/mapper/cryptroot";
      };
    })
  ];
  uefi = test "uefi" ./uefi.py [
    (screen "virtio-vga" 1920 1080)
    ({ lib, ... }: {
      # An own picture with two colors, a clear background and no square shape.
      nerv = {
        bootTheme = true;
        look = "amber";
        script = "chinese";
        logoColor = "own";
        logo = pkgs.writeText "picture.svg" ''
          <svg xmlns="http://www.w3.org/2000/svg" width="300" height="150"><circle cx="75" cy="75" r="70" fill="blue"/><rect x="160" y="10" width="130" height="130" fill="lime"/></svg>
        '';
      };
      boot.loader.grub = { enable = true; efiSupport = true; device = lib.mkForce "nodev"; };
      boot.loader.efi.canTouchEfiVariables = true;
      boot.loader.timeout = 6;
      virtualisation = { useBootLoader = true; useEFIBoot = true; mountHostNixStore = true; };
    })
  ];
  # nerv-update on a complete NixOS configuration: good updates, and every way they can go wrong.
  # It needs the internet, so only its driver is built here. Run it with: result/bin/nixos-test-driver
  update = (test "update" ./update.py [
    (base 1920 1080)
    ({ lib, ... }: {
      virtualisation = {
        memorySize = lib.mkForce 6144;
        diskSize = lib.mkForce 24576;
        writableStore = true;
        writableStoreUseTmpfs = false;
      };
      security.sudo.wheelNeedsPassword = false;
      users.users.alice.extraGroups = [ "wheel" ];
      nix.nixPath = [ "nixpkgs=${pkgs.path}" ];
      nix.settings.substituters = lib.mkForce [ "https://cache.nixos.org" ];
      environment.systemPackages = [ pkgs.git ];
      environment.etc."nerv-new".source = ../nerv;
      environment.etc."seele-new".source = ../../seele/seele;
      environment.etc."nerv-manifest.py".source = ./manifest.py;
      environment.etc."nerv-config.nix".source = ./update-config.nix;
    })
  ]).driver;
  # The login file is replaced with a damaged one.
  fallback = test "fallback" ./fallback.py [
    (base 1920 1080)
    ({ pkgs, lib, ... }: {
      environment.systemPackages = [
        (lib.hiPrio (pkgs.writeShellScriptBin "nerv-greeter-inner" ''
          echo 'this is not QML {' > /tmp/broken.qml
          exec quickshell -p /tmp/broken.qml
        ''))
      ];
    })
  ];
}
