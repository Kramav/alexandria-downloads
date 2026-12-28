# Test SEELE in virtual machines. Needs KVM (hardware virtualization).
#   nix-build tools/vm-test.nix -A alone     without NERV
#   nix-build tools/vm-test.nix -A nerv      beside NERV
#   nix-build tools/vm-test.nix -A logos     own logos; one of them must stop the build
{ nixpkgs ? <nixpkgs>, nerv ? ../../nerv-hyprland }:
let
  pkgs = import nixpkgs { };
  test = name: modules: pkgs.testers.runNixOSTest {
    name = "seele-${name}";
    skipTypeCheck = true;
    skipLint = true;
    nodes.machine = { imports = [ ../seele/seele.nix { seele.enable = true; users.users.alice = { isNormalUser = true; password = "tokyo3"; extraGroups = [ "wheel" ]; }; } ] ++ modules; };
    testScript = builtins.readFile (nerv + "/tools/common.py") + builtins.readFile (./. + "/${name}.py");
  };
  # The emblem of one configuration, without the rest of the system.
  emblem = settings: (pkgs.nixos [ ../seele/seele.nix { seele = { enable = true; } // settings; system.stateVersion = "26.11"; } ]).config.environment.etc."seele/logo.png".source;
  svg = pkgs.writeText "own.svg" ''<svg xmlns="http://www.w3.org/2000/svg" width="300" height="150"><circle cx="75" cy="75" r="70" fill="blue"/></svg>'';
  photo = pkgs.runCommand "photo.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } "magick -size 80x60 gradient:red-blue PNG24:$out";
in
{
  alone = test "alone" [
    ({ pkgs, ... }: {
      virtualisation = { memorySize = 2048; diskSize = 6144; };
      users.users.bob = { isNormalUser = true; };
      environment.systemPackages = [
        (pkgs.runCommandCC "crashy" { } ''
          mkdir -p $out/bin
          echo '#include <stdlib.h>
          int main(void) { abort(); }' > c.c && $CC c.c -o $out/bin/crashy
        '')
      ];
      systemd.services.flaky = { serviceConfig.Type = "oneshot"; script = "test -e /tmp/better"; };
      systemd.user.services.homeflaky = { serviceConfig.Type = "oneshot"; script = "test -e /tmp/better"; };
      specialisation.plain.configuration = { };
      specialisation.more.configuration = {
        environment.systemPackages = [ pkgs.hello ];
        systemd.services.newcomer = { script = "true"; wantedBy = [ "multi-user.target" ]; };
      };
    })
  ];
  nerv = test "nerv" [
    (nerv + "/nerv/nerv.nix")
    {
      nerv = { enable = true; user = "alice"; };
      environment.etc."nerv-add/broken.lua".text = "this is not Lua {";
      environment.etc."nerv-add/last.lua".text = ''hl.bind("SUPER + F12", hl.dsp.exec_cmd("touch /tmp/last-key"))'';
      virtualisation = {
        memorySize = 3072; cores = 4; diskSize = 4096;
        qemu.options = [ "-vga none" "-device virtio-gpu-pci,xres=1920,yres=1080" ];
      };
    }
  ];
  logos = {
    default = emblem { };
    svg = emblem { logo = svg; };
    photoOwn = emblem { logo = photo; logoColor = "own"; };
    photoFails = emblem { logo = photo; };
  };
}
