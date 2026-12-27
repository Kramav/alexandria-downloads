# The /etc/nixos/configuration.nix of the update test: the test machine as a normal NixOS configuration.
{ modulesPath, lib, pkgs, ... }: {
  imports = [
    "${modulesPath}/virtualisation/qemu-vm.nix"
    "${modulesPath}/testing/test-instrumentation.nix"
    ./nerv/nerv.nix
  ];
  nerv = { enable = true; user = "alice"; colors.orange.line = "#ff5511"; };
  networking.hostName = "machine";
  # The disk of a test machine takes no boot loader.
  boot.loader.grub.enable = lib.mkOverride 0 false;
  system.build.installBootLoader = lib.mkDefault "${pkgs.coreutils}/bin/true";
  users.users.alice = { isNormalUser = true; password = "tokyo3"; extraGroups = [ "wheel" ]; };
  security.sudo.wheelNeedsPassword = false;
  nix.nixPath = [ "nixpkgs=${pkgs.path}" ];
  nixpkgs.hostPlatform = "x86_64-linux";
  environment.systemPackages = [ pkgs.git ];
  virtualisation = {
    memorySize = 6144; cores = 4; diskSize = 12288; writableStore = true; writableStoreUseTmpfs = false;
    qemu.options = [ "-vga none" "-device virtio-gpu-pci,xres=1920,yres=1080" ];
  };
  system.stateVersion = lib.trivial.release;
}
