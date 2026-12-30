# NERV Command Center desktop for NixOS and Hyprland (build guide)

> **Takeaway:** copy one folder, [nerv/](nerv/), next to your NixOS configuration, add **two lines**, and rebuild. You get a complete Hyprland desktop in the style of the NERV control room from *Neon Genesis Evangelion*: a dark wall that says what your computer does now, three **MAGI** that talk about it, see-through terminals in front of it, a matching boot menu, start-up, login and lock screen, large alarms with a list of ways to **solve** them, and a **MAGI vote before power off** that shows every megabyte still being written. **Super+Shift+T** changes the look, **Super+Shift+C** changes the clock and **Super+Shift+L** switches the old-screen lines, while it runs, with **no rebuild**.

> **Scope.** NixOS **26.11**, **x86_64**. It works alone or beside [kali.nix](../nixos-kali-workstation/README.md). Installing NixOS itself is in nixos-hyprland-rice-guide.md (not in this download). The design decisions are in PLAN.md (not in this download).

> **Sourcing note (as of 2026-12-29).** **Built and run:** everything in [nerv/](nerv/) was built from NixOS 26.11 (commit `a70507a`) and tested in virtual machines; §7 lists the results. **On a real computer:** one user runs the version of 2026-12-28 on a laptop, without measurements. **Still not tested by us:** speed on a real graphics card, NVIDIA cards, laptop battery and brightness, Bluetooth, and sleep. A second screen was tested only as a virtual one. All pictures here come from the test machines. Ideas came from the projects in §12; all drawings are our own. Details: [verification-log.md](verification-log.md).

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

This desktop uses that language for your own computer. The wall is a dark instrument panel. Lists and bars grow from the left edge, the MAGI stand on the right, and urgent things lie at the bottom.

| Color  | Meaning                            |
|--------|------------------------------------|
| Orange | lines, titles and bars             |
| Green  | calm: the MAGI, and the task code  |
| Yellow | a warning: look when you have time |
| Red    | an alarm: act now                  |
| Hollow | an old number: its source is quiet |

In the amber look, calm things are amber and warnings are bright. Alarms are red in both looks. A word or a number always stands beside the color, so the colors are never the only sign.

**Every shape and every number is a real reading.** Bars, cells and rings are drawn from the same numbers that you read beside them. When a reading does not exist on your computer, its row is missing; it is never invented. Section 9 explains each part.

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

**The password is checked by the system, not by the drawing.** On the login and lock screens, the MAGI vote is only a picture. PAM (Pluggable Authentication Modules, the normal Linux password check) decides. PAM answers in the background. The answer waits until the MAGI finish their debate (section 9.2). The part that keeps the time draws nothing, so a fault in the drawing can never keep you out. The test **guard** proves it with a planted fault.

**Three safety nets stand behind the drawings:**

- **The login fails to draw:** a plain text login starts by itself. **F3** also opens it.
- **The lock program dies:** Hyprland keeps the screen locked, and `hyprlock` takes its place.
- **The whole system is wrong:** the older system is still in the boot menu.

**The power vote is a real check, not a picture.** `nerv-vote` asks three questions before power off, restart and sleep. Section 9 lists them. If the wall is not running, `nerv-power` acts directly, so a broken drawing can never keep the computer on.

**The wall draws only when something changed.** It reads the computer once a second and draws the parts that moved. Behind a full-screen window, or with see-through terminals switched off, it stops. Processor use in the test machine: **about 20% of one core** in view, 10 to 16% behind a see-through terminal, and 3% behind a full screen. That machine has no graphics card, so the processor draws everything; a real computer needs less.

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
  frame = "orange";       # frames of the orange look: "orange", "halfway" or "amber"
  clock = "serif";        # or "cells"
  script = "japanese";    # the large characters: or "chinese" (simplified)
  lines = "auto";         # old-screen lines: only in amber. Or "on", "off"
  motion = true;
  sound = false;          # a sound with each alarm
  glass = true;           # see-through terminals
  dim = 50;               # how dark a see-through terminal is, 0 to 100
  behind = 85;            # brightness of the wall behind windows, 0 to 100
  typing = 50;            # the same while you type
  keyPresses = true;      # the wall steps back while you type; see section 8
  lockAfter = 10;         # minutes
  startupTheme = true;    # the animated start-up picture
  bootTheme = false;      # section 6.3
  colors.orange = { };    # your own colors; see section 9
  # logo = ./my-logo.svg;   # your own picture; see section 9
  heat.yellow = 85;  heat.red = 95;  heat.after = 30;     # degrees and seconds
  battery.yellow = 20;  battery.red = 10;                 # percent left
  disk.yellow = 90;  disk.red = 95;                       # percent used; null = never
  # all limits and times, with what they do: nerv-ctl list
  # alarms.services, alarms.network, alarms.git and warnings.firewall are on
  # (all four are yellow); false = never
  limits.memory = [ 75 90 ];      # yellow and red of a MAGI block, in percent
  limits.graphics = [ 75 90 ];    # graphics, or disk work
  limits.processor = [ 75 90 ];
  limits.waits = { memory = 20; drive = 80; processor = 50; };     # section 9.1
};
```

`look`, `frame`, `clock`, `script`, `lines`, `motion`, `sound`, `glass`, `dim`, `behind` and `typing` are only **starting values**, used at your first login. After that, `nerv-ctl` and the settings page (**Super+F2**) decide, also after a rebuild. To take new values from `nerv.nix`, run `nerv-ctl reset`. The same holds for the limits and times. Older names such as `nerv.alarms.heat` still work.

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

- **Never changed:** `/etc/nixos/configuration.nix` and `~/.config/nerv/user.lua`. If you use `kali.nix` or [SEELE](../seele/README.md), they are updated too.
- **At the end** you see which programs changed, with the old and the new version. ∅ means "not there", ε means "no version number".
- **If something fails,** nothing changes, and the last line says why. The replaced files are kept in `~/.local/state/nerv/backup`.
- **You changed a file inside `/etc/nixos/nerv` by hand?** The command stops and names it. Your own colors belong in `configuration.nix` (section 9), where an update keeps them. `nerv-update --force` replaces the files anyway.
- `nerv-update --check` only tells you whether there is something new.
- **Your configuration is not in `/etc/nixos`?** Write its folder in front: `NERV_CONFIG=~/my-config nerv-update`
- The boot menu, start-up picture and login screen change at the next restart.
- **You come from a version before 2026-12-29? Restart once after this update.** The new wall comes at once, but the volume keys and the new keys (such as **Super+F2**) need the restart. Later updates bring new keys at once.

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
- **"disk at 96% gives one alarm" fails:** the alarm rules are wrong. The twin check at 95% must give a yellow warning and **no** alarm, so an alarm that is always on also fails.
- **"MAGI are red at 90%" fails:** the colors no longer say what the load is.
- **"no color in shell, hypr or waybar" fails:** someone wrote a color outside the two theme files.

Then do six tests by hand:

1. **Lock.** Press **Super+L** and type a wrong password. After about 4 seconds it must say ACCESS DENIED and stay locked. Type a wrong password again: now the debate must take 2 seconds longer, and MELCHIOR must read out TRY 1.
2. **Fault.** Run `sudo systemd-run --unit=demo-fault false`. Within about 12 seconds, the wall and the bar name DEMO-FAULT in yellow. Behind a window, a yellow row stands at the bottom for 15 seconds. **Super+A** opens the log of that service. Clear it with `sudo systemctl reset-failed`.
3. **Text login.** Log out and press **F3** on the login screen. The plain login must appear.
4. **Vote.** Run `systemd-inhibit --what=shutdown --who="Demo" sleep 60` in a terminal. Then choose *Power off* in the power menu (**Super+Escape**). CASPER must refuse with "DEMO ASKS TO WAIT". Press **Esc**.
5. **Writes.** Copy a large file to a slow USB stick and choose *Power off* at once. The MB left must go down to 0, and then the screen must say that the stick is safe to remove.
6. **Settings.** Press **Super+F2** and change *Alarm after* with the right arrow key. In a terminal, `nerv-ctl heat.after` must give the same number. **Backspace** sets it back.

**What was tested for this guide.** [tools/vm-test.nix](tools/vm-test.nix) starts thirteen virtual machines and drives them with real key presses:

- **desktop:** login, all **144** script checks, both looks, both clocks, old-screen lines, keys, the volume display, a permission question refused and allowed, the small tools of the bar opening and closing, screenshot, clipboard, night light, and the wall drawing less behind a terminal and stopping behind a full-screen window.
- **codes:** each number on the wall compared with the system; the MAGI talk about a large new program; a secret word in a window title and behind a program name never appears; heavy work; a service that cannot start (203); a failed `git` command (128); a lost network and a network that you switched off; the advised actions; alerts while the screen is shared; the bar beside the wall; see-through terminals; no counting while locked.
- **vote:** each of the three objections, Esc and Enter, quick presses that must not break a refusal, 200 MB to a slow USB drive with the numbers compared with the kernel, the complete file after the restart, a drive that does not answer, and power off without the wall.
- **alarms:** four alarms at once: the ring in both directions, large and small, Return in the first five seconds and after them, a window that never moves under an alarm, the order of the rows, an alarm that gets worse and comes a second time, the reminder, the list of ways to solve it, an ignored alarm, heat that must last 30 seconds, a change in the settings, and a wall that stops in the middle of an alarm.
- **faults:** real failures: Linux kills a program for lack of memory, a planted file system error and a planted log line of the graphics chip. Then the rules for a wild and a growing program, with invented numbers.
- **guard:** a German keyboard at login and lock, Caps Lock, one warning for one fault, lock refuses and accepts, the debate gets longer with each wrong try, a planted fault in the drawing does not keep the person out, `motion off` skips the wait, a killed lock stays shut, choices survive a restart.
- **boot** and **uefi:** the boot menu on old and new computers, the start-up picture, and the disk password.
- **fallback** and **f3:** the text login appears when the login file is damaged, and on F3 after a log out.
- **large** and **tall:** **2560×1440** and **1080×1920** screens.
- **together:** the desktop beside `kali.nix` with the tool group `top10`. All **144** checks pass there too.

Run them all with `cd ~/nerv-nixos && nix-build ~/nerv-nixos/nerv-hyprland/tools/vm-test.nix`. It needs KVM and about 3 GB of memory for each machine that runs at once. One more machine, `-A update`, tests `nerv-update`; it needs the internet and is not part of the thirteen.

![A refused password on the lock screen](pictures/lock-refused.png)

![One failed service gives one warning](pictures/warning.png)

## 8. Safety

- **Do not lose your way in.** Know your boot menu's older entries before you restart. A text console is on **Ctrl+Alt+F2**.
- **Changing the boot loader can leave a computer that does not start.** That is why `bootTheme` is off. Do §6.3 only with a USB stick that you have tested.
- **Flashing light.** The red of an alarm fades slowly, far below three flashes a second. `nerv-ctl motion off` stops all motion on the wall, login, lock and alarm.
- **The wall knows how fast you type.** It steps back while you type, so someone who sees the wall can see **that** you type. It never knows **which** key. A normal program may not read the keyboard, and that stays so: only the small service `nerv-keys` may. It has no network and no access to your files, and it gives the desktop one number, at most five times a second. **While the screen is locked it does not count,** so your password leaves no trace. To remove the service, set `nerv.keyPresses = false;` and rebuild.
- **The wall shows program names.** Someone who sees your screen can read which program you use. It never shows window titles, file names or what you typed behind a program name.
- **"Safe to remove" has one limit.** It means that Linux wrote everything and let go of the drive. Some drives keep data in their own memory for a moment longer; no program can see that. Wait until the light of the drive is still.
- **"Power off anyway" does what it says.** The refusing program is stopped. The owner of the desktop (`nerv.user`) gets no extra password question after that.
- **"Solve" can close a program or empty the trash.** It never does so by itself: you see the exact command first, and only **Enter** runs it. A program with a window is asked to close, so it can offer to save.
- **A lock screen is not disk encryption.** Someone who takes the computer can read an unencrypted disk. The start-up picture has a field for the disk password, so encryption fits the look.
- **The MAGI never decide about your password.** The system has its answer before the first vote shows. A MAGI that disagrees is only a scene.

## 9. Everyday use

![The shortcut sheet](pictures/key-sheet.png)

**Super+F1** shows all shortcuts, and **Super+F2** all limits and times. The most useful:

| Key               | What it does             |
|-------------------|--------------------------|
| Super+Enter       | terminal                 |
| Super+Space       | start a program          |
| Super+Shift+Q     | close the window         |
| Super+1 … 0       | go to a workspace        |
| Super+Shift+1 … 0 | send the window there    |
| Super+V           | clipboard history        |
| Super+Shift+S     | picture of an area       |
| Super+L           | lock                     |
| Super+Escape      | power menu               |
| Super+F2          | settings                 |
| Super+A           | solve an alarm           |
| Return            | minimize a large alarm   |
| Super+I           | ignore, or hide a row    |
| Super+Tab         | next alarm               |
| Super+Shift+G     | see-through terminals    |
| Super+Shift+T     | change the look          |
| Super+Shift+C     | change the clock         |
| Super+Shift+L     | old-screen lines         |

**The two looks and two clocks.** *Title serif* is the heavy, squeezed lettering of the episode titles. *Status cells* shows 12 cells for hours and 12 for steps of five minutes. The bar, login and lock always keep small exact digits.

![Amber screen with status cells](pictures/wall-amber-cells.png)

**Old-screen lines** are the thin dark lines of the amber look. `auto` shows them only there. **Super+Shift+L** turns them on or off in either look, and your choice then counts for both. `nerv-ctl lines auto` goes back.

**The command behind the keys:**

```bash
nerv-ctl status
nerv-ctl look amber        # orange, amber, toggle
nerv-ctl frame halfway     # frames of the orange look: orange, halfway, amber, toggle
nerv-ctl clock cells       # serif, cells, toggle
nerv-ctl script chinese     # large characters: japanese, chinese, toggle
nerv-ctl lines on          # auto, on, off, toggle
nerv-ctl glass on          # see-through terminals: on, off, toggle
nerv-ctl dim 50            # how dark the terminal is, 0 to 100
nerv-ctl behind 85         # brightness of the wall behind windows, 0 to 100
nerv-ctl typing 50         # the same while you type
nerv-ctl motion off        # no animation, and no debate at login and lock
nerv-ctl sound on
nerv-ctl list               # all limits and times, with their names
nerv-ctl heat.after 45      # one of them; "start" goes back to nerv.nix
nerv-ctl reset
```

**The frame color** is a choice for each computer, because every screen shows orange in its own way. `orange` stands furthest from the warning yellow. `amber` stands furthest from red, but it is close to that yellow, and frames and numbers then have one color. `halfway` lies between them. Every program follows at once; the boot menu and the start-up picture follow `frame` in `configuration.nix` at the next rebuild.

Try `dim` and `behind` until you like them; the change is instant. To keep your numbers on a new installation, write them in `configuration.nix`: `nerv = { dim = 60; behind = 80; };`

### 9.1 Reading the wall

![A terminal over the wall](pictures/terminal.png)

**Top left: the programs** that use the most memory, with their memory and the processor cores that they keep busy. The bars grow from the left edge; the line beside the names is all of your memory. The last line can be a program that uses little memory but the most processor time.

**Right: the MAGI.** Each block fills with cells, and its number stands under its word:

| Block         | Japanese | Chinese | Meaning   |
|---------------|----------|---------|-----------|
| BALTHASAR · 2 | 記憶     | 内存    | memory    |
| CASPER · 3    | 描画     | 绘图    | graphics  |
| CASPER · 3    | 記録     | 记录    | disk work |
| MELCHIOR · 1  | 演算     | 运算    | processor |

If no graphics reading exists, CASPER shows disk work.

**The MAGI talk when something real happens:** a program starts or stops, a large file is written, a build runs. The block that knows the fact lights its frame and says it, for example TAKES 1.4 GB, and a line goes to the program in the list. A fact that Linux does not give is left out. After the talk, the wall is quiet again.

![The MAGI talk about a new program](pictures/talk.png)

**Bottom left: the machine.** Battery with the time left, disks, heat and fan. Each bar has **two small marks: yellow and red**. They are the limits of the warning and of the alarm. Beside this group stands what is wrong, and only then: a failed service, FIREWALL OFF, SYSTEM 34 DAYS (time for an update) or RESTART NEEDED.

**Middle left: the task code** is the program that your computer works on now. CODE is its process number, the same as in `ps` and `btop`. Then come its name, its memory, USER or ROOT, and its PRIORITY (20 is normal, a smaller number goes first). In a terminal, it is the program inside. When the terminal only waits for you, it is the busiest other program.

**Top right:** the time, the name of your computer and the network. The bars beside it are the network traffic.

**A block turns yellow at 75% and red at 90%,** after three readings in a row, about ten seconds. So a short, hard task does not color the wall.

![A wall with many warnings](pictures/warnings.png)

**Red also comes when programs must wait,** at any percentage. "Wait" is the share of the last ten seconds in which at least one program stood in line:

- **MELCHIOR:** above **50%** for the processor.
- **BALTHASAR:** above **20%** for memory.
- **CASPER with disk work:** above **80%** for a drive. For graphics, Linux has no such number, so only the 90% counts.

A red block alone opens no large alarm. A computer that works hard is not broken. Each of these numbers is a setting (`nerv.limits`).

**Old numbers say so.** When a reading stops, its number and bar turn hollow after 5 seconds, and the age counts up: `47 °C   7 S OLD`. After 60 seconds, two lines stand in its place. When all readings stop, NO DATA stands under the clock and in the bar.

**Failure states.** When one of the three really fails, its cells show how, and its word changes:

| Word | Chinese | Block     | What happened                                 |
|------|---------|-----------|-----------------------------------------------|
| 増殖 | 增殖    | BALTHASAR | one program keeps growing, memory fills       |
| 喪失 | 失忆    | BALTHASAR | memory ran out, Linux killed a program        |
| 破損 | 破损    | CASPER    | a drive or a file system counted errors       |
| 否定 | 否定    | CASPER    | the graphics chip hung and started again      |
| 過熱 | 过热    | MELCHIOR  | the processor is too hot                      |
| 暴走 | 失控    | MELCHIOR  | an unused program takes a core for 10 minutes |

"Growth" is a guess from ten minutes of readings: the memory of one program rose all the time, and at this speed the memory is full in less than 30 minutes. The memory, drive and chip failures are events that Linux itself reports.

**The bar** shows three small cells for the same three blocks, the numbers `DISK`, `MEM` and `CPU`, and **the name of everything that is wrong**, red first. `+2` means that two more have no room. While a program uses the microphone or the camera, the bar names it. The line under the bar takes the worst color.

**Behind a see-through terminal** the whole wall stays, only darker. Does it disturb your reading? Run `nerv-ctl behind 50`, or a higher `nerv-ctl dim`. **The wall steps back while you type** (brightness **50**) and returns to **85** about one and a half seconds after the last key. To keep it steady, set `typing` as high as `behind`: `nerv-ctl typing 85`.

**The settings page, Super+F2,** lists all limits and times. The arrow keys choose and change, and a change works at once. Below the list you read the same change as a command, as a line for `nerv.nix`, and the file that it writes. **Backspace** goes back to the start value.

![The settings page](pictures/settings.png)

### 9.2 Lock, warnings and alarms

**A terminal** shows its process number, shell, terminal line (`PTS/3`), USER or ROOT, and priority. New splits and tabs in the same window stay clean.

**Login and lock** stand where the wall stands, so nothing jumps when you unlock. Below the password field is the language of your keyboard. When Caps Lock is on, **CAPS LOCK IS ON** takes its place.

![The MAGI deliberate after one wrong password](pictures/lock-debate.png)

**The MAGI deliberate before they answer.** They sleep until your first letter. After Enter, they read out real facts, and the three then vote **one after the other**.

- **Length, from Enter to the desktop:** **4.5 seconds** if you locked by hand. If the screen locked by itself: **2.5 seconds** in the first 5 minutes, **4.5 seconds** in the first hour, then **7.5 seconds**. The login takes 7.5 seconds.
- **Each wrong password adds 2 seconds** until the debate is 12 seconds long. A right password sets the count back to zero. Another person at the login does not.
- **Sometimes they disagree.** One of the three votes against the other two. Then the two convince the one, or MELCHIOR alone convinces the two. This adds about 5 seconds. It happens when a fact gives doubt, such as a new USB device, and else about **1 time in 6** with a right password and **1 time in 4** with a wrong one. Not after an absence of less than 5 minutes. All three numbers are on the settings page.
- **A vote never opens the lock.** The system checked your password before the first vote shows. A wrong password always ends in ACCESS DENIED.
- **The extra time has content:** the MAGI read out each earlier wrong try, with its time. If you see tries that you did not make, somebody else typed at your computer.
- **No patience today?** `nerv-ctl motion off` answers at once.

![BALTHASAR remembers two wrong tries and disagrees; MELCHIOR and CASPER say yes](pictures/lock-doubt.png)

**Warnings are yellow. Alarms are red,** in both looks. Nothing here ever moves the wall or a window: warnings and alarms lie **on top**.

**A warning** lights up on the wall and in the bar. When windows cover the wall, a yellow row (注意, attention) lies at the bottom for **15 seconds**. Only the two newest have a row; the first one counts the others ("AND 3 MORE"). The bar keeps the name until the problem is solved.

**An alarm** (警報, alarm) is large for **6 seconds**, with a picture that is drawn from the real numbers. Then it lies as a band over the bottom of the screen. You have three answers:

1. **Super+A** opens **Solve**: up to four ways out, what each one gives, and the exact command. The arrow keys choose, **Enter** runs it, and **Esc** goes back. Nothing runs without Enter.
2. **Return** minimizes the alarm. It becomes a red row at the bottom. This also happens by itself after **15 seconds**.
3. **Super+I** ignores it. The alarm leaves the screen, but the wall stays red until the problem is solved.

![A full disk](pictures/alarm.png)

![Ways to solve it](pictures/solve.png)

**In the first five seconds of an alarm, Return still belongs to your program,** so an alarm never swallows a line that you type. The button counts down.

**An alarm that you minimized speaks again.** If the problem gets worse, the alarm comes back large and says SECOND TIME, once at each step: a disk at 97 and 99%, a battery at 7, 5 and 3%. If it only stays, the row grows to a band for 5 seconds, after 10 minutes and then every 30 minutes. An ignored alarm comes back only when the problem gets worse.

**Several alarms** stand in a ring, the most urgent first: battery, heat and damaged data, then cores and memory, then graphics and disk. **Super+Tab** goes to the next one, **Super+Shift+Tab** goes back. A click on a red row makes it large again.

![Several alarms in a ring](pictures/alarm-ring.png)

| Problem         | Color          | Its number                    | Super+A                  |
|-----------------|----------------|-------------------------------|--------------------------|
| No network      | yellow         | 101, "network unreachable"    | opens the network menu   |
| Service failed  | yellow         | its real exit code or signal  | opens its log            |
| Git failed      | yellow, 10 s   | its real exit code            | no advice                |
| Firewall off    | yellow         | none                          | no advice                |
| Too hot         | yellow, red    | degrees Celsius               | Solve                    |
| Battery low     | yellow, red    | percent left                  | Solve                    |
| Disk full       | yellow, red    | percent used                  | Solve                    |
| Cores jammed    | red            | programs in line per core     | Solve                    |
| A failure state | red, or yellow | how often it happened         | Solve, or the report     |

- **Too hot** needs **30 seconds** above 95 °C without a break, or a chip that slows itself down. One short peak is no alarm; the row counts `3 OF 30 S`. The alarm ends after 60 seconds at 90 °C or less.
- **Cores jammed** means that for one minute at least four programs stood in line for each core.
- **203** means that a service could not be started, often because the file is missing. **128** is every fatal error of Git.
- Every alarm that you answered stays in the list of messages.

**While you share or record the screen,** yellow rows wait until you stop, because they name services and programs. An alarm still comes at once, but it names no program. This sees every program that takes the picture through PipeWire, as browsers and OBS do. A tool that copies the screen in another way is not seen. The wall itself still shows program names.

To switch one off: `nerv.alarms.network = false;`, and the same for `git` and `services`. `nerv.warnings.firewall = false;` does it for the firewall. The limits of battery, disk and heat can be `null`: never.

**Japanese or Chinese.** `nerv-ctl script chinese` changes all large characters at once to simplified Chinese; `japanese` goes back. The boot menu and the start-up picture follow `script` in `configuration.nix` at the next rebuild. Each word is a true label; the sources are in [verification-log.md](verification-log.md).

![The wall in Chinese](pictures/wall-chinese.png)

### 9.3 The power vote

*Sleep*, *Restart* and *Power off* in the power menu call the MAGI. The show takes about four seconds, plus three for the last screen.

| Block     | Its question                                                             |
|-----------|--------------------------------------------------------------------------|
| MELCHIOR  | Does heavy work run? (above 40%, a NixOS build, `dd`, `rsync`, `ffmpeg`) |
| BALTHASAR | Is data still being written?                                             |
| CASPER    | Did a program ask the system to wait?                                    |

![Data still being written before power off](pictures/vote-writing.png)

![CASPER refuses because a program asks to wait](pictures/vote-refused.png)

- **承認** agrees, **否決** refuses. A refusal shows its reason in the middle and waits for you: **hold Enter for one second** to go on anyway, **Esc** goes back. Quick presses do nothing. If a second block also refuses, it asks again.
- **Enter** skips the show, but never the questions.
- **CODE** is the old Unix run level: **0** power off, **6** restart. Sleep shows the kind that your computer uses, **S3** or **S0**.
- **Writing** starts at once. You see the drive, the MB left and the time left. The first three seconds say MEASURING. If a drive stops, the block says NO PROGRESS, and holding Enter goes on without it.
- **USB drives** are unmounted, and the screen names those that are safe to remove. A drive that a program still uses is not named.

**Small tools have no title bar.** Volume, network, Bluetooth and `btop` open from the bar. **Click the same icon again** to close one, or press **Super+Shift+Q**. **Esc** also closes volume, network and Bluetooth; in `btop`, press **q**.

**Included comforts:** messages (SwayNotificationCenter), our own volume and brightness display, our own permission window, clipboard history (`cliphist`), screenshots with drawing (`grimblast`, `satty`), color picker (`hyprpicker`), night light (`hyprsunset`), files with thumbnails and archives (Thunar), USB drives (`udiskie`), network and Bluetooth menus, sound mixer (`pavucontrol`), screen arrangement (`nwg-displays`), `btop`, `fastfetch` and Firefox.

**Your own changes** go in `~/.config/nerv/user.lua`. It is read last, so it wins. For example:

```lua
hl.monitor({ output = "DP-1", mode = "2560x1440@144", position = "0x0", scale = "1" })
hl.bind("SUPER + M", hl.dsp.exec_cmd("spotify"), { description = "Music" })
```

**Your own colors** go in `/etc/nixos/configuration.nix`, so that an update keeps them. The names are in `/etc/nixos/nerv/themes/orange.json`. Every program follows after a rebuild:

```nix
nerv = { enable = true; user = "alice"; colors.orange = { line = "#ff5511"; num = "#ffcc00"; }; };
```

**Your own logo.** The boot menu, start-up, login and lock screens show our own emblem, a cell with a cut letter N. To use another picture:

1. Put an SVG or PNG file **beside** the folder `nerv`, not inside it, because an update replaces that folder. For example:

   ```bash
   sudo cp ~/Downloads/my-logo.svg /etc/nixos/my-logo.svg
   ls /etc/nixos
   ```

   The list must show `my-logo.svg`. If your configuration is a flake in Git, also run `sudo git -C /etc/nixos add my-logo.svg`.

2. Open the configuration with `sudo nano /etc/nixos/configuration.nix` and name the file there. `./` means "in the same folder as this file":

   ```nix
   nerv = { enable = true; user = "alice"; logo = ./my-logo.svg; };
   ```

3. Run `sudo nixos-rebuild switch`. The lock screen changes at once, the other three at the next restart.

- **`logoColor = "screen";`** is the normal setting. Only the shape counts, and it takes the color of the screen: orange, amber, or red after a wrong password. The picture needs a **clear background**; the build stops and says so if it has none.
- **`logoColor = "own";`** keeps the colors of the picture.
- **`logo = null;`** shows no logo.

## 10. Troubleshooting

- **The login is plain text.** The drawn login failed. Read why: `journalctl -b -t nerv-login`. You can log in and work as normal.
- **The screen is black after login.** Press **Ctrl+Alt+F2**, log in, and read `journalctl --user -b`. Start the older system from the boot menu if you cannot fix it.
- **The wall or bar is missing.** `systemctl --user status nerv-wall nerv-bar`. Each restarts by itself after a crash.
- **"NERV has its own login screen" stops the build.** Another login program is on; see §6.2, steps 3 and 4.
- **Hyprland shows a settings error at the top of the screen.** The mistake is almost always in `~/.config/nerv/user.lua`.
- **The wall uses too much power.** `nerv-ctl motion off`. It already slows down behind a see-through terminal and on battery, and stops behind a full-screen window. `nerv-ctl glass off` makes it stop as soon as any window is open on the workspace.
- **Some newer programs keep their own colors.** GNOME programs made with libadwaita accept dark mode but not other themes.
- **`nerv-update` says that you changed files by hand.** See [6.4](#64-update).
- **`kitty` ignores the colors.** Your own `~/.config/kitty/kitty.conf` is read after ours. Remove its color lines.

## 11. What it unlocks

- **A council that remembers:** the separate module [SEELE](../seele/README.md) adds **Super+S**, a staged call that tells you what happened since you last asked. Any module can add a key like this: NERV reads each file in `/etc/nerv-add/` that ends in `.lua`. A file that ends in `.json` adds a group to the settings page. A service of a module can also wait for `nerv-unlocked.target`, which starts at each unlock.
- **A security workstation with this face:** add [kali.nix](../nixos-kali-workstation/README.md). The Shield cells then show its firewall and Tor.
- **Your own panels:** each shape is a small file in `nerv/shell/kit/`. Add a reading to `nerv/bin/nerv-sense`, then draw it in `Wall.qml`.
- **A third look:** add a JSON file in `nerv/themes/`, and its name in `nerv.nix`, `nerv-ctl` and `Look.qml`.

## 12. Further reading

- Hyprland wiki — `https://wiki.hypr.land`
- Quickshell documentation — `https://quickshell.org`
- The example projects that gave ideas, and what we took from each: PLAN.md §3 (not in this download)
- *Neon Genesis Evangelion*, NERV and MAGI belong to their owners. This is an unofficial fan work. The official NERV logo and pictures from the series are not included.
