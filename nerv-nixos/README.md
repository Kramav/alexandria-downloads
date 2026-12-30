# NERV desktop and Kali tools for NixOS

> **Takeaway:** two parts that work alone or together on NixOS **26.11** (**x86_64**). **NERV** is a complete Hyprland desktop in the style of the control room in *Neon Genesis Evangelion*. **kali.nix** adds Kali-style security tools. **Try NERV in a window first**; that changes nothing on your system.

> **Tested in virtual machines, and in use on one real laptop.** Most real hardware is still untested. Keep your present system in the boot menu until you are happy (step 5).

> **Folders.** Only two folders matter, and every command below gives the full path. You can copy each block as it is, **from any folder**.
> - `~/nerv-nixos`: the download. `~` is your home folder, for example `/home/alice`.
> - `/etc/nixos`: the configuration of your system. NixOS makes it when you install. If you keep yours somewhere else, use that folder instead.

![The wall in Command orange](nerv-hyprland/pictures/wall-orange.png)

> **You already have NERV, and want the newest version?** Go to [step 6](#6-update). It is one command.

## 1. Download

Run this as your normal user, not as root. It makes the folder `~/nerv-nixos`:

```bash
curl -L https://github.com/Kramav/alexandria-downloads/releases/download/nerv-nixos/nerv-nixos.tar.gz | tar xz -C ~
```

Check it:

```bash
ls ~/nerv-nixos
```

You must see `README.md`, `nerv-hyprland`, `nixos-kali-workstation` and `seele`.

**No network on that computer?** On another computer, open the same address in a browser and copy the file `nerv-nixos.tar.gz` to a USB stick. On the NixOS computer, copy it from the stick into your home folder. Then run:

```bash
tar xzf ~/nerv-nixos.tar.gz -C ~
```

## 2. Try NERV in a window

You need hardware virtualization (KVM), about 4 GB of free memory, and time for a download of several gigabytes. Start it on a computer that already shows a desktop.

```bash
cd ~/nerv-nixos
nix --extra-experimental-features 'nix-command flakes' run ~/nerv-nixos/nerv-hyprland/nerv#vm
```

Log in as `nerv` with the password `nerv`. The picture is slower here than on a real computer, because the processor draws it. Close the window to stop.

The test disk is the file `~/nerv-nixos/tokyo-3.qcow2`. To remove it:

```bash
rm ~/nerv-nixos/tokyo-3.qcow2
```

## 3. Install

1. Copy the parts that you want into `/etc/nixos`. For NERV:

   ```bash
   sudo cp -r ~/nerv-nixos/nerv-hyprland/nerv /etc/nixos/
   ```

   For the Kali tools:

   ```bash
   sudo cp ~/nerv-nixos/nixos-kali-workstation/config/kali.nix /etc/nixos/
   ```

2. Check the result:

   ```bash
   ls /etc/nixos
   ```

   You must see these names. `nerv` and `kali.nix` are the new ones:

   ```
   configuration.nix  hardware-configuration.nix  kali.nix  nerv
   ```

3. Open your configuration file:

   ```bash
   sudo nano /etc/nixos/configuration.nix
   ```

4. Near the top is a list named `imports`. Add the last two lines below to it. Type them exactly like this; `./` means "in the same folder as this file". Leave out a part that you did not copy:

   ```nix
   imports =
     [ # Include the results of the hardware scan.
       ./hardware-configuration.nix
       ./nerv/nerv.nix
       ./kali.nix
     ];
   ```

5. Add these lines directly below the `];` of that list. Use **your** login name; the command `whoami` prints it:

   ```nix
   nerv = { enable = true; user = "alice"; };
   kali = { enable = true; user = "alice"; desktop = "none"; toolsets = [ "top10" ]; };
   ```

   `toolsets = [ "top10" ];` keeps the first download small. Delete that part later to get all 14 groups.
6. In the same file, remove the lines that turn on another login screen or desktop, such as `services.displayManager.sddm.enable = true;`. If you forget a login screen, the build stops and tells you. Save with **Ctrl+O**, **Enter**, and leave with **Ctrl+X**.
7. Test the build. This does not change your system. It leaves a link named `result` in `~/nerv-nixos`, which you can delete:

   ```bash
   cd ~/nerv-nixos
   sudo nixos-rebuild build
   ```

8. Make it the next system. Do **not** use `switch` from inside another desktop:

   ```bash
   sudo nixos-rebuild boot
   ```

9. Restart the computer.

**Is `/etc/nixos` a flake in Git?** After step 1, run this, or the build does not see the new files. Leave out a part that you did not copy:

```bash
sudo git -C /etc/nixos add nerv kali.nix
```

## 4. Test

Run both scripts **on the finished system, as your normal user**. For NERV, in a terminal inside the desktop:

```bash
bash ~/nerv-nixos/nerv-hyprland/tools/test-desktop.sh
```

It must end with **0 failed**. For the Kali tools:

```bash
bash ~/nerv-nixos/nixos-kali-workstation/tools/test-system.sh
```

It must end with **All checks passed** when all groups are installed. With `top10` only, exactly **five** checks fail, because they need other groups: the tool list, `hashcat`, `mimikatz`, `trufflehog` and `mat2`.

**Super+F1** shows all keys. **Super+Enter** opens a terminal. **Super+Shift+T** changes the colors, **Super+Shift+C** the clock, and **Super+Shift+L** turns the old-screen lines on or off. **Super+A** shows ways to solve an alarm, **Super+F2** opens the settings, and **Super+Shift+G** turns see-through terminals on or off.

**Windows of our own:** **Super+M** music, **Super+G** Steam games, **Super+D** Discord, **Super+C** an AI helper of your choice. Discord and the AI window do nothing until you set them up; the first **Enter** in them shows how. Firefox and films have the style by themselves. Each one can be switched off: see the settings list in the guide.

## 5. Undo

1. Restart and choose an older entry in the boot menu.
2. Remove the lines from steps 3.4 and 3.5: `sudo nano /etc/nixos/configuration.nix`. Put back the lines from step 3.6.
3. Run `sudo nixos-rebuild boot`

## 6. Update

Run this as your normal user, in any folder:

```bash
nerv-update
```

It downloads the newest NERV (and `kali.nix` and SEELE, if you use them), builds it, and switches only if the build works. It never changes `configuration.nix`.

**Your version is from before 2026-12-29?** Restart once after this update. The volume keys and the new keys need it.

**You see `nerv-update: command not found`?** Your NERV is older than this command. Get it one time from the download:

```bash
curl -L https://github.com/Kramav/alexandria-downloads/releases/download/nerv-nixos/nerv-nixos.tar.gz | tar xz -C ~
bash ~/nerv-nixos/nerv-hyprland/nerv/bin/nerv-update
```

**You use only `kali.nix`, without NERV?** Run the download line from step 1 and the copy line for the Kali tools from step 3.1 again. Then run `sudo nixos-rebuild switch`

## 7. More

- [NERV guide](nerv-hyprland/README.md): all settings, the optional boot menu, NVIDIA and other open points, troubleshooting.
- [The list of essentials](nerv-hyprland/README.md#912-the-list-of-essentials): an optional file, `nerv-essentials.nix`, with programs for development, security surveys and care of the computer.
- [SEELE guide](seele/README.md): an optional third part. Super+S then opens a staged call from SEELE, which tells you what happened since you last asked. Install it once; after that, `nerv-update` renews it too. From this download, copy it with `sudo cp -r ~/nerv-nixos/seele/seele /etc/nixos/` and go on with step 3 of its guide.
- [Kali guide](nixos-kali-workstation/README.md): all tool groups, graphics card settings, **the legal limits**, practice targets.
- **Warning:** use the security tools only on systems that you own or have written permission to test.
