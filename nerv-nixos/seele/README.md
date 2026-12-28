# SEELE: what happened on this computer since you last asked?

> **Takeaway:** a separate NixOS module, `seele.nix`. The command `seele` answers one question from real records: **what happened since I last asked?** It names crashed programs, failed services, disks that fill up, new things that start by themselves, and your own updates. It also keeps **appointments**. It works on **every NixOS desktop**; beside [NERV](../nerv-hyprland/README.md) it also gets a key, **Super+S**.

> **State (2026-12-27).** The report and the appointments work now, as text. The black slabs with red letters are drawn in mockups/hearing.html (not in this download) and are **not built yet**. The plan is in PLAN.md (not in this download).

> **Sourcing note (as of 2026-12-27).** **Built and run:** everything in [seele/](seele/), in virtual machines with NixOS 26.11. Results are in [verification-log.md](verification-log.md). **Not tested:** real hardware.

> **Unofficial fan work.** *Neon Genesis Evangelion* and SEELE belong to their owners. The emblem in the files is our own drawing, not the official one.

## 1. What you're recreating

In the series, SEELE is the council of black stones that calls NERV to account. Here you call the council, and the **computer** must explain itself.

The MAGI of the NERV desktop show what is true **now**. A service that failed at night and came back is green again in the morning. SEELE remembers it.

SEELE never comes by itself, with one exception that you order: an appointment.

## 2. Difficulty, time, cost

**Difficulty:** beginner; you edit one text file. · **Time:** about **5 min** · **Cost:** **free**

**You need:** a computer with NixOS. NERV is not needed.

## 3. Install

**Folders.** Every command below gives the full path, so you can copy each block from any folder.

- `~/seele`: the download. `~` is your home folder, for example `/home/alice`.
- `/etc/nixos`: the configuration of your system. NixOS makes it when you install.
- `/etc/nixos/seele`: the module. You make it in step 2.

1. Download, as your normal user. This makes the folder `~/seele`:

   ```bash
   curl -L https://github.com/Kramav/alexandria-downloads/releases/download/seele/seele.tar.gz | tar xz -C ~
   ```

2. Copy the module into your configuration, and look at the result:

   ```bash
   sudo cp -r ~/seele/seele /etc/nixos/
   ls /etc/nixos/seele
   ```

   You must see `bin`, `logo.svg` and `seele.nix`.
3. Open your configuration file:

   ```bash
   sudo nano /etc/nixos/configuration.nix
   ```

4. Add `./seele/seele.nix` to the list named `imports` near the top. `./` means "in the same folder as this file":

   ```nix
   imports =
     [ ./hardware-configuration.nix
       ./seele/seele.nix
     ];
   ```

5. Add this line directly below the `];` of that list. Save with **Ctrl+O**, **Enter**, and leave with **Ctrl+X**:

   ```nix
   seele.enable = true;
   ```

6. Build and switch:

   ```bash
   sudo nixos-rebuild switch
   ```

7. **With NERV:** log out and in again. The key Super+S works after that.

**Is `/etc/nixos` a flake in Git?** Run this before step 6, or the build does not see the new files:

```bash
sudo git -C /etc/nixos add seele
```

**Updates.** With NERV, `nerv-update` also renews `/etc/nixos/seele`. Without NERV, do steps 1 and 6 again, and replace the folder in between:

```bash
sudo rm -r /etc/nixos/seele
sudo cp -r ~/seele/seele /etc/nixos/
```

**Remove it:** delete the two lines from steps 4 and 5, and run `sudo nixos-rebuild switch`. To delete its saved files too: `rm -r ~/.local/state/seele`

## 4. Use it

### The hearing

```bash
seele          # look; saves nothing
seele done     # look, and mark it as read; the next hearing starts here
```

On NERV, **Super+S** shows the same report. **Enter** marks it as read. Every other key leaves and saves nothing.

What happened without you stands first. Your own updates stand last. The last line of each finding says who did it:

- **Without you:** a crash, or a failed service.
- **By you or a program:** the computer cannot know. A disk grew, or something in your home folder starts by itself now.
- **By you:** a change of the system, which needs your password.

### Appointments

```bash
seele at 23:00 "stop working"
seele at +20m "tea"
seele at "2027-01-15 09:30" "call the bank"
seele list
seele cancel 1
```

At that time a message with your words appears and **stays until you close it**. It waits while the screen is locked, shared, or full of one program. Was the computer off? Then the appointment opens your next hearing.

## 5. How it works

| Question                            | Real source                                     |
|-------------------------------------|-------------------------------------------------|
| Did a program crash?                | the crash recorder of systemd, in the journal   |
| Did a service fail?                 | the system journal, also if it recovered        |
| Did a disk fill up?                 | space in use now, against the last hearing      |
| Does something new start by itself? | service and autostart folders, old and new      |
| Did you change the system?          | NixOS generations and `nix store diff-closures` |

### When "nothing found" means "clear"

Each check asks one exact question. The answer is **clear** only if all three are true: the source was readable, it covers the **whole** time since the last hearing, and it would have recorded the event.

- **Clear:** all three are true. "No service failed" is then a fact.
- **Partly clear:** nothing was found, but the records start later. Old records get deleted when the journal is full.
- **Not readable:** the source did not answer. This is **not** the same as "nothing happened".
- **Not known yet:** the first hearing has nothing to compare with.

**ALL CLEAR** stands only if all five checks are clear. It means that these five things are fine. It does **not** mean "nobody broke in": no check here asks that question.

### What it cannot see

- A disk that grew by **less than 1 GB** is not reported. It gives the amount, not the cause.
- A program that the kernel stopped because memory was full did not "crash". A service that ended this way counts as failed.
- Something that started by itself and removed itself again before you asked.
- Flatpak programs, `cron` tables, and the start files of your shell.
- A system version that you deleted cannot be compared.

### What it saves

Only two files, both plain text, in `~/.local/state/seele/`. `last.json` is written only when you mark a hearing as read. `appointments.json` changes when you use `seele at` or `cancel`, and when an appointment is done. An empty file `lock` stands beside them.

**Privacy.** The report holds names of programs and services. It never holds window titles or program arguments, which can contain passwords. Programs of other people on the same computer appear without their name. Nothing leaves the computer.

## 6. Options

```nix
seele = {
  enable = true;
  key = "SUPER + S";          # only with NERV; null = no key
  logo = ./my-seele.svg;      # SVG or PNG; null = no emblem. Default: our own emblem
  logoColor = "screen";       # "screen" = red like the letters, "own" = the colors of your picture
};
```

**Your own emblem** will stand at the top of each slab. Until the slabs are built, the picture is only checked and stored.

1. Copy your picture to `/etc/nixos/my-seele.svg`, **not** into `/etc/nixos/seele`, because an update replaces that folder.
2. Add the line `logo = ./my-seele.svg;` as above.
3. The picture needs a clear background with `"screen"`. If it has none, the build stops and says so.

**Another desktop than NERV?** Bind a key to `seele window` in a terminal, for example `kitty seele window`.

## 7. Test it

1. Run `seele done`, and then `seele`. It must say **ALL CLEAR**. If it says "Not readable", go to section 8.
2. Plant a failed service. This one does nothing and then fails:

   ```bash
   systemd-run --user --unit=planted false
   seele
   ```

   The report must now say **planted failed once**, and ALL CLEAR must be gone. If ALL CLEAR is still there, the check does not work.
3. Run `systemctl --user reset-failed planted`, and then `seele` again. The finding must **stay**: SEELE reports what happened, not what is true now.
4. Run `seele at +1m "test"`. The message must come after one minute.

The full test for virtual machines is [tools/vm-test.nix](tools/vm-test.nix).

## 8. If something does not work

- **"You have no right to read the system journal":** your user is not an administrator. Add this to `configuration.nix`, rebuild, and log in again. It lets that user read **all** system logs:

  ```nix
  users.users.alice.extraGroups = [ "systemd-journal" ];
  ```

- **"This computer does not record crashes":** `systemd.coredump.enable` is `false` in your configuration.
- **Super+S does nothing:** log out and in again. Does Super+F1 not list it? Then your NERV is older than this module: run `nerv-update`.
- **An appointment did not come:** run `seele list`, and then `systemctl --user status seele-due`.

## 9. What it unlocks

The same report, in the shape of the council: black slabs that rise, one for each finding. They read `seele --json`, which already exists.
