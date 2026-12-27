# NERV Command Center desktop for NixOS and Hyprland (build guide)

> **Takeaway:** copy one folder, [nerv/](nerv/), next to your NixOS configuration, add **two lines**, and rebuild. You get a complete Hyprland desktop in the style of the NERV control room from *Neon Genesis Evangelion*: a wall of live, color-coded status shapes, and a matching start-up, login, lock screen and alarm. **Super+Shift+T** changes the look, **Super+Shift+C** changes the clock and **Super+Shift+L** switches the old-screen lines, while it runs, with **no rebuild**.

> **Scope.** NixOS **26.11**, **x86_64**. It works alone or beside [kali.nix](../nixos-kali-workstation/README.md). Installing NixOS itself is in nixos-hyprland-rice-guide.md (not in this download). The design decisions are in PLAN.md (not in this download).

> **Sourcing note (as of 2026-12-27).** **Built and run:** everything in [nerv/](nerv/) was built from NixOS 26.11 (commit `a70507a`) and tested in virtual machines; §7 lists the results. **On a real computer:** one user runs it on a laptop (2026-12-27), without measurements. **Still not tested by us:** speed on a real graphics card, NVIDIA cards, laptop battery and brightness, Bluetooth, and sleep. A second screen was tested only as a virtual one. All pictures here come from the test machines. Ideas came from the projects in §12; all drawings are our own. Details: [verification-log.md](verification-log.md).

![The wall in Command orange](pictures/wall-orange.png)

## Contents

1. [What you're recreating](#1-what-youre-recreating)
2. [Difficulty · time · cost](#2-difficulty--time--cost)
3. [Parts and rough cost](#3-parts-and-rough-cost)
4. [Build options (A / B / C)](#4-build-options-a--b--c)
5. [How it works](#5-how-it-works)
6. [Build](#6-build)
7. [Test it](#7-test-it)
8. [Safety](#8-safety)
9. [Everyday use](#9-everyday-use)
10. [Troubleshooting](#10-troubleshooting)
11. [What it unlocks](#11-what-it-unlocks)
12. [Further reading](#12-further-reading)

## 1. What you're recreating

In *Neon Genesis Evangelion* (1995), the NERV headquarters runs on three computers named MELCHIOR, BALTHASAR and CASPER. Together they are the **MAGI**, and they vote on every large decision. Their screens use few words: black glass, orange lines, six-sided cells, and one red wall when something is wrong.

This desktop uses that language for your own computer. **Color and pattern come first, words second, numbers last.**

| State   | Command orange   | Amber screen       | Meaning    |
|---------|------------------|--------------------|------------|
| Resting | dim outline      | dim outline        | not in use |
| Working | filled orange    | filled amber       | normal use |
| Good    | green, thin fill | bright, thin fill  | healthy    |
| High    | yellow stripes   | amber stripes      | look soon  |
| Fault   | red with a cross | white with a cross | act now    |

Each state has its own pattern as well as its own color. The one-color amber look and color-blind readers lose nothing.

**Every shape on the wall is a real reading.** MELCHIOR fills up with processor use, BALTHASAR with memory and CASPER with graphics. If no graphics reading exists, CASPER shows disk work instead and says so.

## 2. Difficulty · time · cost

**Difficulty:** beginner–intermediate. You edit one text file. · **Time:** about **10 min** of work, plus the download · **Cost:** **free**

**Size, measured on 2026-12-26:** the complete test system, with the desktop and all its programs, is **6.6 GiB** on disk. A system that already has a desktop needs less extra space.

## 3. Parts and rough cost

**A computer running NixOS 26.11** · 1 · Options: A, B, C
**x86_64** processor and a graphics card that Hyprland supports. AMD and Intel graphics work with the drivers in the kernel. NVIDIA cards need extra settings; read the NVIDIA page of the Hyprland wiki first *(placeholder — unverified)*.
Buy: free download from `https://nixos.org/download`
> Do not start on the only computer you have the night before you need it. Option A changes nothing.

**The folder [nerv/](nerv/)** · 1 · Options: A, B, C
The module `nerv.nix` and its drawings, colors and scripts. Copy the **whole folder**: `nerv.nix` reads the other files.

**Programs** · installed for you · Options: B, C
Hyprland **0.57.2**, Quickshell **0.3.2**, `kitty` **0.51.1**, Waybar **0.16.0**, `rofi` **2.1.1** and the comforts in §9. Versions are as of 2026-12-26.

## 4. Build options (A / B / C)

- **A — look first:** start the desktop in a window (§6.1). Nothing on your system changes. The processor draws the picture there, so motion is slow.
- **B — the desktop:** add `nerv.nix` to your system (§6.2). This is the normal choice. Your boot menu stays as it is.
- **C — with the boot menu:** B, plus a NERV boot menu (§6.3). It needs the **GRUB** boot loader. If you do not use GRUB now, this is the riskiest step of the guide.

## 5. How it works

**One folder, three jobs.** `nerv.nix` installs the programs and starts them in the right order. `nerv/shell/` draws the wall, login, lock and alarm with one set of parts. `nerv/themes/` holds two small files with every color.

**Why a switch needs no rebuild.** Both looks are always installed, side by side. The command `nerv-ctl` does two things: it writes your choice to one small file, and it moves one link to the other look. The wall watches the file and changes at once. The other programs read their colors through the link and are told to read again.

- Your choice: `~/.local/state/nerv/settings.json`
- A copy for the login screen: `/var/lib/nerv/settings.json`

The login screen accepts only known words from that copy. A damaged file gives the default look, not a broken login.

**The password is checked by the system, not by the drawing.** The MAGI vote is only a picture. PAM (Pluggable Authentication Modules, the normal Linux password check) decides. The lock screen shows the vote after PAM answers.

**Three safety nets stand behind the drawings:**

- **The login fails to draw:** a plain text login starts by itself. **F3** also opens it.
- **The lock program dies:** Hyprland keeps the screen locked, and `hyprlock` takes its place.
- **The whole system is wrong:** the older system is still in the boot menu.

**The wall stops when you cannot see it.** With a window on the workspace, the wall goes dim and stops drawing. In the test machine its processor use fell from about **150%** to **1%** of one core. The first number is high because that machine has no graphics card.

## 6. Build

> **You already have NERV?** Do not repeat these steps. Go to [6.4 Update](#64-update): it is one command.

**Get the files** on the NixOS computer, with no Git and no account. Run this as your normal user, from any folder. It makes the folder `~/nerv-nixos` (`~` is your home folder):

```bash
curl -L https://github.com/Kramav/alexandria-downloads/releases/download/nerv-nixos/nerv-nixos.tar.gz | tar xz -C ~
```

The guide you read now is `~/nerv-nixos/nerv-hyprland/README.md` there. The download also holds `kali.nix`, and a short start page for both, `~/nerv-nixos/README.md`.

**Folders.** Every command below gives its full path, so it works from any folder. `~/nerv-nixos` is the download. `/etc/nixos` is the configuration of your system; if you keep yours somewhere else, use that folder instead.

### 6.1 Option A — try it in a window

You need Nix and hardware virtualization (KVM).

1. Start it. The test disk lands in the folder where you are, so go to the download first:

   ```bash
   cd ~/nerv-nixos
   nix --extra-experimental-features 'nix-command flakes' run ~/nerv-nixos/nerv-hyprland/nerv#vm
   ```

2. Log in as `nerv` with the password `nerv`.
3. Close the window to stop. To remove the test disk, run `rm ~/nerv-nixos/tokyo-3.qcow2`

### 6.2 Option B — add it to your system

1. Copy the whole folder into your configuration folder. This makes `/etc/nixos/nerv/`:

   ```bash
   sudo cp -r ~/nerv-nixos/nerv-hyprland/nerv /etc/nixos/
   ```

2. Open the configuration with `sudo nano /etc/nixos/configuration.nix`. Add `./nerv/nerv.nix` to the `imports` list that is already there, and the `nerv` line below the list. `./` means "in the same folder as this file". Use your own login name.

   ```nix
   imports = [ ./hardware-configuration.nix ./nerv/nerv.nix ];
   nerv = { enable = true; user = "alice"; };
   ```

3. Turn off your present login screen, if you have one. Remove lines such as `services.displayManager.sddm.enable = true;` or the same with `gdm` or `lightdm`. If you forget, the build stops and tells you.
4. With `kali.nix`, also set `kali.desktop = "none";`
5. If your configuration is a **flake in Git**, run `sudo git -C /etc/nixos add nerv`. Flakes do not see new files before that.
6. Test the build: `cd ~/nerv-nixos && sudo nixos-rebuild build`. This does not change your system. It leaves a link named `result` in `~/nerv-nixos`, which you can delete.
7. Make it the next system: `sudo nixos-rebuild boot`
8. Restart. Do **not** use `switch` from inside another desktop: it replaces the login screen under you.

**Settings you can change in `nerv.nix`'s options:**

```nix
nerv = {
  enable = true;
  user = "alice";         # this person's look also shows on the login screen
  look = "orange";        # or "amber"
  clock = "serif";        # or "cells"
  lines = "auto";         # old-screen lines: only in amber. Or "on", "off"
  motion = true;
  sound = false;          # a sound with each alarm
  keyPresses = true;      # the typing history on the wall; see section 8
  lockAfter = 10;         # minutes
  startupTheme = true;    # the animated start-up picture
  bootTheme = false;      # section 6.3
  colors.orange = { };    # your own colors; see section 9
  alarms = { battery = 10; disk = 95; heat = 95; services = true; };   # null = never
};
```

`look`, `clock`, `lines`, `motion` and `sound` are only **starting values**, used at your first login. After that, `nerv-ctl` and its three keys decide, also after a rebuild. To take new values from `nerv.nix`, run `nerv-ctl reset`.

The keyboard layout comes from `services.xserver.xkb.layout`, the usual NixOS setting.

### 6.3 Option C — the NERV boot menu

**You already use GRUB:** set `nerv.bootTheme = true;` and rebuild.

**You use systemd-boot** (the usual choice on newer computers): it cannot show pictures, so you must change to GRUB. Read all steps before you start.

1. Make a NixOS USB stick and check that your computer starts from it. It is your way back.
2. Turn **Secure Boot** off if it is on. This guide does not cover GRUB with Secure Boot.
3. Find your boot folder: `findmnt -t vfat`. It is usually `/boot`.
4. Change the boot lines in your configuration:

   ```nix
   boot.loader.systemd-boot.enable = false;
   boot.loader.grub = { enable = true; efiSupport = true; device = "nodev"; };
   boot.loader.efi.canTouchEfiVariables = true;
   boot.loader.efi.efiSysMountPoint = "/boot";     # the folder from step 3
   nerv.bootTheme = true;
   ```

5. Run `sudo nixos-rebuild boot` and read the last lines. They must say that GRUB was installed, with no error.
6. Restart. If the menu does not come, open your computer's own boot list (often F12, F11 or Esc) and choose **Linux Boot Manager**, the old entry, or the USB stick.

If another system such as Windows is on the computer, add `boot.loader.grub.useOSProber = true;` to list it *(placeholder — unverified in this guide's tests)*.

![The boot menu](pictures/boot-menu.png)

### 6.4 Update

Run this as your normal user, in any folder. It is also in the power menu (**Super+Escape**, *Update NERV*):

```bash
nerv-update
```

It downloads the newest files, builds them in a copy, and switches only if the build works. Then the wall and the bar start again with the new files. Your open windows stay.

- **Never changed:** `/etc/nixos/configuration.nix` and `~/.config/nerv/user.lua`. If you use `kali.nix`, it is updated too.
- **If something fails,** nothing changes, and the last line says why. The replaced files are kept in `~/.local/state/nerv/backup`.
- **You changed a file inside `/etc/nixos/nerv` by hand?** The command stops and names it. Your own colors belong in `configuration.nix` (section 9), where an update keeps them. `nerv-update --force` replaces the files anyway.
- `nerv-update --check` only tells you whether there is something new.
- **Your configuration is not in `/etc/nixos`?** Write its folder in front: `NERV_CONFIG=~/my-config nerv-update`
- The boot menu, start-up picture and login screen change at the next restart.

**Your NERV is older than this command** (you see `nerv-update: command not found`)? Get it one time from the download. After that, `nerv-update` is enough:

```bash
curl -L https://github.com/Kramav/alexandria-downloads/releases/download/nerv-nixos/nerv-nixos.tar.gz | tar xz -C ~
bash ~/nerv-nixos/nerv-hyprland/nerv/bin/nerv-update
```

## 7. Test it

Run [tools/test-desktop.sh](tools/test-desktop.sh) **inside the desktop, as your normal user**:

```bash
bash ~/nerv-nixos/nerv-hyprland/tools/test-desktop.sh
```

It takes less than a minute and changes the look a few times. The last line must say **0 failed**. The checks can fail; these are worth reading:

- **"wall changes to amber" fails:** the live switch is broken. Run `systemctl --user status nerv-wall`.
- **"disk at 96% gives one alarm" fails:** the alarm rules are wrong. The twin check at 95% must give **no** alarm, so an alarm that is always on also fails.
- **"no color in shell, hypr or waybar" fails:** someone wrote a color outside the two theme files.

Then do three tests by hand:

1. **Lock.** Press **Super+L** and type a wrong password. It must say ACCESS DENIED and stay locked.
2. **Fault.** Run `sudo systemd-run --unit=demo-fault false`. Within about 12 seconds, one alarm appears and one SERVICES cell turns red with a cross. Clear it with `sudo systemctl reset-failed`.
3. **Text login.** Log out and press **F3** on the login screen. The plain login must appear.

**What was tested for this guide.** [tools/vm-test.nix](tools/vm-test.nix) starts nine virtual machines and drives them with real key presses:

- **desktop:** login, all **85** script checks, both looks, both clocks, old-screen lines, the key press count, keys, screenshot, clipboard, night light, and the wall stopping behind a window.
- **guard:** one alarm for one fault, lock refuses and accepts, a killed lock stays shut, a second refusal right after the first shows too, choices survive a restart.
- **boot** and **uefi:** the boot menu on old and new computers, the start-up picture, and the disk password.
- **fallback** and **f3:** the text login appears when the login file is damaged, and on F3 after a log out.
- **large** and **tall:** **2560×1440** and **1080×1920** screens.
- **together:** the desktop beside `kali.nix` with the tool group `top10`. All **85** checks pass there too.

Run them all with `cd ~/nerv-nixos && nix-build ~/nerv-nixos/nerv-hyprland/tools/vm-test.nix`. It needs KVM and about 3 GB of memory for each machine that runs at once. A tenth machine, `-A update`, tests `nerv-update`; it needs the internet and is not part of the nine.

![A refused password on the lock screen](pictures/lock-refused.png)

![One failed service raises one alarm](pictures/alarm.png)

## 8. Safety

- **Do not lose your way in.** Know your boot menu's older entries before you restart. A text console is on **Ctrl+Alt+F2**.
- **Changing the boot loader can leave a computer that does not start.** That is why `bootTheme` is off. Do §6.3 only with a USB stick that you have tested.
- **Flashing light.** The alarm fades slowly, one time every two seconds, far below three flashes a second. `nerv-ctl motion off` stops all motion on the wall, login, lock and alarm.
- **The wall counts your key presses.** It shows how much you typed in the last ten minutes, so someone who sees the wall can see **when** you typed. It never knows **which** key. A normal program may not read the keyboard, and that stays so: only the small service `nerv-keys` may. It has no network and no access to your files, and it gives the desktop one number, at most once a second. To remove the service and the strip, set `nerv.keyPresses = false;` and rebuild.
- **A lock screen is not disk encryption.** Someone who takes the computer can read an unencrypted disk. The start-up picture has a field for the disk password, so encryption fits the look.

## 9. Everyday use

![The shortcut sheet](pictures/key-sheet.png)

**Super+F1** shows all shortcuts. The most useful:

| Key                | What it does            |
|--------------------|-------------------------|
| Super+Enter        | terminal                |
| Super+Space        | start a program         |
| Super+Shift+Q      | close the window        |
| Super+1 … 0        | go to a workspace       |
| Super+Shift+1 … 0  | send the window there   |
| Super+V            | clipboard history       |
| Super+Shift+S      | picture of an area      |
| Super+L            | lock                    |
| Super+Escape       | power menu              |
| Super+Shift+T      | change the look         |
| Super+Shift+C      | change the clock        |
| Super+Shift+L      | old-screen lines        |

**The two looks and two clocks.** *Title serif* is the heavy, squeezed lettering of the episode titles. *Status cells* shows 12 cells for hours and 12 for steps of five minutes. The bar, login and lock always keep small exact digits.

![Amber screen with status cells](pictures/wall-amber-cells.png)

**Old-screen lines** are the thin dark lines and dark corners of the amber look. `auto` shows them only there. **Super+Shift+L** turns them on or off in either look, and your choice then counts for both. `nerv-ctl lines auto` goes back.

![Orange look with old-screen lines](pictures/wall-orange-lines.png)

**The command behind the keys:**

```bash
nerv-ctl status
nerv-ctl look amber        # orange, amber, toggle
nerv-ctl clock cells       # serif, cells, toggle
nerv-ctl lines on          # auto, on, off, toggle
nerv-ctl motion off
nerv-ctl sound on
nerv-ctl reset
```

**The wall, cell by cell:**

- **Cores:** one cell per processor thread. Above 32 threads, one cell stands for two.
- **Services:** network, message bus, permissions, login, system log, clock, Bluetooth. The eighth cell is everything else. A failed service shows its name beside the title.
- **The name above the clock** is the name of your computer (`networking.hostName`).
- **Shield:** firewall on · system less than 30 days old · Tor running.
- **Heat** appears only if your computer has a sensor for it.
- **Key presses:** how much you typed in about the last ten minutes, newest on the right. Full height is ten presses a second. The strip also counts while windows cover the wall, and starts empty at each login.

**Included comforts:** messages (SwayNotificationCenter), volume and brightness display (SwayOSD), clipboard history (`cliphist`), screenshots with drawing (`grimblast`, `satty`), color picker (`hyprpicker`), night light (`hyprsunset`), files with thumbnails and archives (Thunar), USB drives (`udiskie`), network and Bluetooth menus, sound mixer (`pavucontrol`), permission questions (`hyprpolkitagent`), screen arrangement (`nwg-displays`), `btop`, `fastfetch` and Firefox.

**Your own changes** go in `~/.config/nerv/user.lua`. It is read last, so it wins. For example:

```lua
hl.monitor({ output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = "1" })
hl.bind("SUPER + M", hl.dsp.exec_cmd("spotify"), { description = "Music" })
```

**Your own colors** go in `/etc/nixos/configuration.nix`, so that an update keeps them. The names are in `/etc/nixos/nerv/themes/orange.json`. Every program follows after a rebuild:

```nix
nerv = { enable = true; user = "alice"; colors.orange = { line = "#ff5511"; num = "#ffcc00"; }; };
```

## 10. Troubleshooting

- **The login is plain text.** The drawn login failed. Read why: `journalctl -b -t nerv-login`. You can log in and work as normal.
- **The screen is black after login.** Press **Ctrl+Alt+F2**, log in, and read `journalctl --user -b`. Start the older system from the boot menu if you cannot fix it.
- **The wall or bar is missing.** `systemctl --user status nerv-wall nerv-bar`. Each restarts by itself after a crash.
- **"NERV has its own login screen" stops the build.** Another login program is on; see §6.2, steps 3 and 4.
- **Hyprland shows a settings error at the top of the screen.** The mistake is almost always in `~/.config/nerv/user.lua`.
- **The wall uses too much power.** `nerv-ctl motion off`. It already stops behind windows and on battery.
- **Some newer programs keep their own colors.** GNOME programs made with libadwaita accept dark mode but not other themes.
- **`nerv-update` says that you changed files by hand.** See [6.4](#64-update).
- **`kitty` ignores the colors.** Your own `~/.config/kitty/kitty.conf` is read after ours. Remove its color lines.

## 11. What it unlocks

- **A security workstation with this face:** add [kali.nix](../nixos-kali-workstation/README.md). The Shield cells then show its firewall and Tor.
- **Your own panels:** each shape is a small file in `nerv/shell/kit/`. Add a reading to `nerv/bin/nerv-sense`, then draw it with `Cluster` or `Cell` in `Wall.qml`.
- **A third look:** add a JSON file in `nerv/themes/`, and its name in `nerv.nix`, `nerv-ctl` and `Look.qml`.

## 12. Further reading

- Hyprland wiki — `https://wiki.hypr.land`
- Quickshell documentation — `https://quickshell.org`
- The example projects that gave ideas, and what we took from each: PLAN.md §3 (not in this download)
- *Neon Genesis Evangelion*, NERV and MAGI belong to their owners. This is an unofficial fan work. The official NERV logo and pictures from the series are not included.
