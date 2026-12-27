# flake.nix - optional. kali.nix works without it. This file adds:
#   nix run .#vm        try the whole system in a window, change nothing
#   nix build .#iso     make a live USB image, like Kali Live
# Login for both: kali / kali. Never put them on a network you do not trust.
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";

      demo = {
        imports = [ ./kali.nix ];
        kali = { enable = true; user = "kali"; desktop = "xfce"; };
        users.users.kali = {
          isNormalUser = true;
          extraGroups = [ "wheel" ];
          initialPassword = "kali";
        };
        networking.hostName = "kali-nix";
        system.stateVersion = "26.11";
      };

      vm = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          demo
          ({ modulesPath, ... }: {
            imports = [ "${modulesPath}/virtualisation/qemu-vm.nix" ];
            virtualisation = { memorySize = 4096; cores = 4; diskSize = 20480; };
          })
        ];
      };

      iso = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          demo
          ({ modulesPath, ... }: {
            imports = [ "${modulesPath}/installer/cd-dvd/iso-image.nix" ];
            isoImage.makeEfiBootable = true;
            isoImage.makeUsbBootable = true;
          })
        ];
      };
    in
    {
      nixosModules.default = ./kali.nix;
      apps.${system}.vm = {
        type = "app";
        program = "${vm.config.system.build.vm}/bin/run-kali-nix-vm";
      };
      packages.${system}.iso = iso.config.system.build.isoImage;
    };
}
