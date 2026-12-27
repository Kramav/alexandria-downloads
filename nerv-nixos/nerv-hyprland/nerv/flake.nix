# flake.nix - optional. nerv.nix works without it. This file adds:
#   nix run .#vm      try the desktop in a window, change nothing
# Login: nerv / nerv. The screen is drawn by the processor there, so it is slower than on a real computer.
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      vm = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          ./nerv.nix
          ({ modulesPath, ... }: {
            imports = [ "${modulesPath}/virtualisation/qemu-vm.nix" ];
            nerv = { enable = true; user = "nerv"; };
            users.users.nerv = { isNormalUser = true; extraGroups = [ "wheel" ]; initialPassword = "nerv"; };
            networking.hostName = "tokyo-3";
            system.stateVersion = "26.11";
            virtualisation = {
              memorySize = 4096;
              cores = 4;
              diskSize = 8192;
              qemu.options = [ "-vga none" "-device virtio-vga,xres=1920,yres=1080" ];
            };
          })
        ];
      };
    in
    {
      nixosModules.default = ./nerv.nix;
      apps.${system}.vm = { type = "app"; program = "${vm.config.system.build.vm}/bin/run-tokyo-3-vm"; };
    };
}
