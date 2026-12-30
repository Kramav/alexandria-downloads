# SEELE: what happened on this computer since you last asked?

> **Takeaway:** a separate NixOS module, `seele.nix`. It answers one question from real records: **what happened since I last asked?** It names crashed programs, failed services, disks that fill up, new things that start by themselves, and your own updates. It also keeps **appointments**. Beside [NERV](../nerv-hyprland/README.md) it is a **call on your screen** (**Super+S**): stone slabs with red letters speak one after another. As text it works on **every NixOS desktop**.

![The call: the record of NERV on the left, five stone slabs with red letters on the right](pictures/call.png)

> **State (2026-12-29).** Everything in this guide is built, the call too. The plan is in PLAN.md (not in this download), the design of the call in CALL-DESIGN.md (not in this download).

> **Sourcing note (as of 2026-12-29).** **Built and run:** everything in [seele/](seele/), in virtual machines with NixOS 26.11. Results are in [verification-log.md](verification-log.md). **Not tested:** real hardware.

> **Unofficial fan work.** *Neon Genesis Evangelion* and SEELE belong to their owners. The emblem in the files is our own drawing, not the official one. The font [Archivo](seele/font/OFL.txt) is free under the Open Font License.

## 1. What you're recreating

In the series, SEELE is the hidden council behind NERV. It first shows itself as a committee of men at a table, and later as a ring of numbered stones. In episode 20 its members name, one after another, what went wrong at NERV. Here **you** sit at NERV's main computer, and SEELE calls you. **NERV writes the record on the left, and SEELE speaks on the right,** exactly where the MAGI stand on the wall. Slab **01** is the chairman, who opens and closes the call. From **02** on, each slab names one thing that happened to your computer. The call is staged; the facts in it are real.

The MAGI of the NERV desktop show what is true **now**. A service that failed at night and came back is green again in the morning. SEELE remembers it.

SEELE comes by itself in two cases only: for an appointment that you made, and **at most once a day** when something new happened without you. You can turn the second one off.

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

   You must see `bin`, `font`, `logo.svg`, `seele.nix` and `shell`.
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

**Updates.** With NERV, you do this install only once. After it, `nerv-update` also renews `/etc/nixos/seele`, with every new file in it. Without NERV, do steps 1 and 6 again, and replace the folder in between:

```bash
sudo rm -r /etc/nixos/seele
sudo cp -r ~/seele/seele /etc/nixos/
```

**Remove it:** delete the two lines from steps 4 and 5, and run `sudo nixos-rebuild switch`. To delete its saved files too: `rm -r ~/.local/state/seele`

## 4. Use it

### The call (with NERV)

**Super+S** makes the call, or answers one. It opens in about 10 seconds; any key shows everything at once.

| Key          | What it does                                         |
|--------------|------------------------------------------------------|
| Left, Right  | choose a slab; its sentence stands on the left       |
| Up or Down   | go closer, and back                                  |
| Enter        | mark **all** as read; the next hearing starts here   |
| Esc          | hang up; saves nothing                               |

- At most **six** slabs stand there. A line under the list says how many more there are; the command `seele` lists them all.
- The list on the left has the same findings. Below it stand the sentence of the chosen slab, who did it, and the command to look further, for example `LOOK  systemctl --user status backup`.
- A slab **without light** is a question that has no full answer. See section 5.
- An alarm of NERV lies above the call for six seconds, and the call waits so long. Messages of other programs wait until it ends.

**SEELE calls you.** After you log in or unlock, a band may appear at the bottom: **SEELE CALLS**, with the number of findings. Its upper edge is a light that gets shorter. It comes at most once a day, and only if something new happened that you did not do yourself. It takes no key and no click, moves no window, and leaves after 12 seconds. It never comes while the screen is locked, shared, or full of one program. To turn it off, see section 6.

![The band at the bottom: SEELE calls](pictures/incoming.png)

### The report as text

```bash
seele          # look; saves nothing
seele done     # look, and mark it as read; the next hearing starts here
```

If the call cannot be drawn, Super+S shows this text in a window.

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

With NERV, a band with your words appears at the bottom and **stays until you answer**: Super+S, then any key. On other desktops it is a normal message that stays until you close it. It waits while the screen is locked, shared, or full of one program. Was the computer off? Then the appointment opens your next hearing.

![An appointment: slab 01 says TEA](pictures/appointment.png)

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
- **Unknown yet:** the first hearing has nothing to compare with.

**ALL CLEAR** stands only if all five checks are clear. It means that these five things are fine. It does **not** mean "nobody broke in": no check here asks that question.

### What it cannot see

- A disk that grew by **less than 1 GB** is not reported. It gives the amount, not the cause.
- A program that the kernel stopped because memory was full did not "crash". A service that ended this way counts as failed.
- Something that started by itself and removed itself again before you asked.
- Flatpak programs, `cron` tables, and the start files of your shell.
- A system version that you deleted cannot be compared.

### What it saves

Four files, all plain text, in `~/.local/state/seele/`. An empty file `lock` stands beside them.

- `last.json`: written only when you mark a hearing as read.
- `appointments.json`: changes when you use `seele at` or `cancel`, when an appointment comes, and when it is done.
- `rung.json`: the day on which SEELE last called by itself, and for what. Written only when it calls.
- `settings.json`: only what you changed with `seele calls`, `seele motion` or the settings page of NERV.

**Privacy.** The report holds names of programs and services. It never holds window titles or program arguments, which can contain passwords. Programs of other people on the same computer appear without their name. Nothing leaves the computer.

## 6. Options

```nix
seele = {
  enable = true;
  key = "SUPER + S";          # only with NERV; null = no key
  calls = true;               # false = SEELE never calls by itself; appointments still come
  motion = true;              # false = no opening, everything stands there at once
  logo = ./my-seele.svg;      # SVG or PNG; null = no emblem. Default: our own emblem
  logoColor = "screen";       # "screen" = red like the letters, "own" = the colors of your picture
};
```

**Without a rebuild:** `seele calls off` and `seele motion off` change these two at once. `on` switches back, and `start` goes back to the value above. With NERV, both stand in the settings page (**Super+F2**), group SEELE.

**Your own emblem** opens each call.

1. Copy your picture to `/etc/nixos/my-seele.svg`, **not** into `/etc/nixos/seele`, because an update replaces that folder.
2. Add the line `logo = ./my-seele.svg;` as above.
3. The picture needs a clear background with `"screen"`. If it has none, the build stops and says so.

**Colors.** The left side follows NERV's look. The slabs stay violet and red in every look. `nerv-ctl motion off` also counts here. `nerv-ctl script chinese` changes the large words of the call to simplified Chinese as well.

**Another desktop than NERV?** Bind a key to `seele call`. It should draw the same call on Hyprland, Sway and Niri *(only tested with NERV)*. For the text, bind `kitty seele window`.

## 7. Test it

1. Run `seele done`, and then `seele`. It must say **ALL CLEAR**. If it says "Not readable", go to section 8.
2. Plant a failed service. This one does nothing and then fails:

   ```bash
   systemd-run --user --unit=planted false
   seele
   ```

   The report must now say **planted failed once**, and ALL CLEAR must be gone. If ALL CLEAR is still there, the check does not work.
3. Run `systemctl --user reset-failed planted`, and then `seele` again. The finding must **stay**: SEELE reports what happened, not what is true now.
4. Run `seele at +1m "test"`. The band, or on other desktops the message, must come after one minute.
5. With NERV: press Super+S. A slab must say **PLANTED FAILED**. Press Esc, press Super+S again: it must still be there. Press Enter, and call again: it must be gone.

The full test for virtual machines is [tools/vm-test.nix](tools/vm-test.nix).

## 8. If something does not work

- **"You have no right to read the system journal":** your user is not an administrator. Add this to `configuration.nix`, rebuild, and log in again. It lets that user read **all** system logs:

  ```nix
  users.users.alice.extraGroups = [ "systemd-journal" ];
  ```

- **"This computer does not record crashes":** `systemd.coredump.enable` is `false` in your configuration.
- **Super+S does nothing:** log out and in again. Does Super+F1 not list it? Then your NERV is older than this module: run `nerv-update`.
- **Super+S shows text in a window:** the page did not start. Run `seele call` in a terminal; it prints the reason.
- **SEELE never calls by itself:** it may be right, because nothing new happened. See why it last called: `cat ~/.local/state/seele/rung.json`
- **An appointment did not come:** run `seele list`, and then `systemctl --user status seele-due`.

## 9. What it unlocks

Your own pages. `seele --json` gives the whole report to any program, with the sentences of each slab.
