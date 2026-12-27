# NERV desktop and Kali tools for NixOS

> **Takeaway:** two parts that work alone or together on NixOS **26.11** (**x86_64**). **NERV** is a complete Hyprland desktop in the style of the control room in *Neon Genesis Evangelion*. **kali.nix** adds Kali-style security tools. **Try NERV in a window first**; that changes nothing on your system.

> **Tested in virtual machines only.** Nobody has run this on a real graphics card yet. Keep your present system in the boot menu until you are happy (step 5).

![The wall in Command orange](nerv-hyprland/pictures/wall-orange.png)

## 1. Download

```bash
curl -L https://github.com/Kramav/alexandria-downloads/releases/download/nerv-nixos/nerv-nixos.tar.gz | tar xz
cd nerv-nixos
```

**No network on that computer?** Open the same address in a browser on another computer, copy the file to a USB stick, and unpack it with `tar xzf nerv-nixos.tar.gz`.

## 2. Try NERV in a window

You need hardware virtualization (KVM), about 4 GB of free memory, and time for a download of several gigabytes.

```bash
nix --extra-experimental-features 'nix-command flakes' run ./nerv-hyprland/nerv#vm
```

Log in as `nerv` with the password `nerv`. The picture is slower here than on a real computer, because the processor draws it. To remove the test disk later, delete the file `tokyo-3.qcow2`.

## 3. Install

1. Copy the parts that you want:

   ```bash
   sudo cp -r nerv-hyprland/nerv /etc/nixos/
   sudo cp nixos-kali-workstation/config/kali.nix /etc/nixos/
   ```

2. Open your configuration: `sudo nano /etc/nixos/configuration.nix`
3. Add the files to the `imports` list that is already there. Leave out the part that you do not want:

   ```nix
   imports = [
     ./hardware-configuration.nix
     ./nerv/nerv.nix
     ./kali.nix
   ];
   ```

4. Add these lines below it. Use **your** login name; `whoami` prints it:

   ```nix
   nerv = { enable = true; user = "alice"; };
   kali = { enable = true; user = "alice"; desktop = "none"; toolsets = [ "top10" ]; };
   ```

   `toolsets = [ "top10" ]` keeps the first download small. Delete that part later to get all 14 groups.
5. Remove the lines that turn on another login screen or desktop, such as `services.displayManager.sddm.enable = true;`. If you forget a login screen, the build stops and tells you.
6. Test the build. This changes nothing:

   ```bash
   sudo nixos-rebuild build
   ```

7. Make it the next system, then restart. Do **not** use `switch` from inside another desktop:

   ```bash
   sudo nixos-rebuild boot
   ```

**Is your configuration a flake in Git?** Run `git add` on the new files first. Flakes do not see new files before that.

## 4. Test

Run both scripts **on the finished system, as your normal user**, from the `nerv-nixos` folder:

```bash
bash nerv-hyprland/tools/test-desktop.sh
bash nixos-kali-workstation/tools/test-system.sh
```

- The first must end with **0 failed**.
- The second must end with **All checks passed** when all groups are installed. With `top10` only, exactly **five** checks fail, because they need other groups: the tool list, `hashcat`, `mimikatz`, `trufflehog` and `mat2`.

**Super+F1** shows all keys. **Super+Shift+T** changes the colors and **Super+Shift+C** changes the clock.

## 5. Undo

Restart and choose an older entry in the boot menu. Then remove the added lines and run `sudo nixos-rebuild boot`.

## 6. More

- [NERV guide](nerv-hyprland/README.md): all settings, the optional boot menu, NVIDIA and other open points, troubleshooting.
- [Kali guide](nixos-kali-workstation/README.md): all tool groups, graphics card settings, **the legal limits**, practice targets.
- **Warning:** use the security tools only on systems that you own or have written permission to test.
