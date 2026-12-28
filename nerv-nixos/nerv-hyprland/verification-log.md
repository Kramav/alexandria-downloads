# NERV desktop — verification log

> Working log for [README.md](README.md), [nerv/](nerv/) and PLAN.md (not in this download). Pass 1: **2026-12-26**. Pass 2: **2026-12-27** (§7, public download and NERV beside Kali). Pass 3: **2026-12-27** (§8, key presses, MAGI bars, old-screen lines). It records what was built, tested and measured, how, and with what result.

## 1. Method

- **Build source:** NixOS **26.11**, nixpkgs commit `a70507a5bf7d2cf17e49402ec3da4471a4d2867d`.
- **Test machines:** the NixOS test driver, inside a Docker container with hardware virtualization (KVM). Each machine: 4 processor threads, 3 GB of memory, a virtual screen, and **no graphics card** (the processor draws).
- **Input:** real key presses on a virtual keyboard. Results are read from the system log, from the programs themselves, and from screenshots that were looked at by eye.
- **Re-run:** `nix-build tools/vm-test.nix -A desktop` (or `guard`, `boot`, `uefi`, `fallback`, `f3`, `large`, `tall`, `together`).

## 2. Results

All eight machines finished with exit code 0 in one final run on 2026-12-26, on the files as committed.

- **desktop — PASS.** Wrong login password refused, right one accepted. `tools/test-desktop.sh`: **77 passed, 0 failed**. Both looks, both clocks, launcher, power menu, key sheet, files, terminal, screenshot file, clipboard menu, night light, floating window.
- **guard — PASS.** One made-up failed service gave one alarm, one fault cell and no second alarm. The lock refused a wrong password and accepted the right one. After `kill -9` the session stayed locked and `hyprlock` opened it with the password. Look and clock survived a restart, also on the login screen.
- **boot — PASS.** GRUB picture on an old-style (BIOS) computer, start-up picture, disk password field with cells, start from the encrypted disk. The menu keeps "All configurations".
- **uefi — PASS.** GRUB picture on a UEFI computer, in Amber.
- **fallback — PASS (positive control).** A damaged login file gave the text login, and that login started the desktop.
- **f3 — PASS.** Log out returned to the login; F3 opened the text login.
- **large and tall — PASS.** 2560×1440 and 1080×1920, checked by eye.
- **Second screen, tried by hand — PASS.** A virtual second screen showed the net, the bar and a clock.

## 3. Measurements

- **Size of the complete test system:** **6.6 GiB** in 1,452 store paths (`nix path-info -S`).
- **Wall, processor use** (share of one core, no graphics card, 1920×1080): **154.6%** in view, **1.0%** behind a window (final run; an earlier run gave 144.4% and 0.4%). With motion off and no window: **2.5%**.
- **Memory of the helpers:** wall 144 MiB, bar 60, USB 57, volume display 48, network 45, messages 44, permission questions 37. The whole machine used **1.1 GB** with one terminal open.

## 4. Faults found by the tests, and fixed

- **Test that could not fail:** `pgrep -f name` found its own shell, so the first F3 and login checks passed with a broken login. Patterns now start with a bracket, for example `[g]reeter.qml`. The rerun failed at once and showed the real fault below.
- **Login did not draw:** a property named `top` is reserved in Qt. The text login had already taken over by itself.
- **Second lock did not start:** `hyprlock` 0.9.7 wants a number after `--immediate`. The screen stayed locked, but nobody could unlock it from there. The option was removed.
- **Second lock was black:** `hyprlock` ignores a value on the same line as `{`. It accepted the password, but showed no field.
- **The wall did not freeze:** behind a window it still used **105%** of one core, because each new reading was animated. Readings now stop too.
- **Window theme did not switch:** `gsettings` had no schema files. `dconf` is used instead.
- **Messages started twice:** the message bus starts `swaync` by its own name. The service now has that name.
- **Screenshots landed in the home folder:** nothing had made `Pictures`. The usual folders are now made at login.
- **Floating windows were as big as the screen.** They now get two thirds of it.
- **Two login programs at once** were possible with `kali.desktop = "xfce"`. The build now stops with a message.
- **Test faults, not desktop faults:** the first boot test used a graphics card with no boot picture, typed the disk password too early, and did not format the disk.

## 5. Checks by reading or evaluation only

- **Beside kali.nix:** `nerv.nix` and `kali.nix` (`desktop = "none"`) evaluate together. Built and started together in pass 2 (§7).
- **Guards:** `bootTheme` without GRUB stops the build with the planned message.
- **Lua settings:** the example file that comes with Hyprland 0.57.2 is `hyprland.lua`, and it is the format used here.
- **Versions in 26.11:** Hyprland 0.57.2, Quickshell 0.3.2, Waybar 0.16.0, `kitty` 0.51.1, `rofi` 2.1.1 (the plan said 2.1.2, from unstable), `hyprlock` 0.9.7, `swaync` 0.12.6. **Verified** from the built packages.

## 6. Open items

- **Open:** speed, memory and power use on a real graphics card.
- **Open:** NVIDIA cards.
- **Open:** battery cell and battery alarm, brightness keys, heat sensor, Bluetooth, Wi-Fi icon, sleep and wake. The alarm rules for battery and heat were tested with made-up readings only.
- **Open:** change from systemd-boot to GRUB on an installed system; `useOSProber`.
- **Open:** sound with alarms; color picker; screen sharing. They are installed, but nobody listened or looked.

## 7. Pass 2, 2026-12-27: NERV beside Kali, and the public download

**NERV and kali.nix on one computer** (test `together`; Kali tool group `top10`; `kali.desktop = "none"`)

- **Verified:** `test-desktop.sh` gives **77 passed, 0 failed** beside `kali.nix`.
- **Verified:** of the 16 checks in `test-system.sh`, 11 pass. The other **five** need tool groups that were left out, and the test accepts exactly those five.
- **Not tested:** all 14 Kali groups together with NERV.

**Faults found and fixed**

- **Python without its libraries:** NERV installed a plain `python3`, and it replaced the one from `kali.nix` that has `scapy` and `pwntools`. NERV's now has lower priority. Found by "python can import exploit libraries".
- **Questionnaire in the first terminal:** with `kali.nix`, a new user's first terminal showed the Z Shell setup questions. Found by looking at the screenshot. `kali.nix` now turns them off, and `together` checks it.
- **Test faults, not desktop faults:** the test computer ran on battery power, and programs started up to 12 seconds later. Fixed waits then failed (wall, bar, clipboard menu). The tests now wait until the wall, bar and menu are really there. The first run had no hardware virtualization and does not count.

**Public download** (package `nerv-nixos`, built by Alexandria's `publish.py`)

- **Verified:** the public `curl` line works in a container with no sign-in. All **74** files match the local build in content and in "can run" marks. The `.zip` opens with no errors.
- **Verified:** `curl`, `tar` and `gzip` are in the default NixOS system (`nixos/modules/config/system-path.nix`), so the line needs nothing extra.
- **Verified:** `nix run .#vm`, with the command from the start page and flakes turned off, starts from the downloaded copy. Login and wall appeared. It ran without a window; the picture was read from the machine.
- **Verified:** **all nine machines** finished with exit code 0 from the downloaded copy. Boot, start-up, large and tall pictures were looked at again.
- **Verified (positive control):** the publishing check finds all seven planted faults and accepts a clean file.
- **Install steps rewritten (2026-12-27, user request):** every command now gives its full path. **Verified** by following them from the unrelated folder `/usr`, with a `configuration.nix` made by `nixos-generate-config`: the download lands in `~/nerv-nixos`, `/etc/nixos` holds the four names, and `nixos-rebuild dry-build` accepts NERV and `kali.nix` together. The full-path commands for both windows and the USB image evaluate. The Kali window and the USB image were **not started**.

## 8. Pass 3, 2026-12-27: changes after the first use on a real computer

The user installed NERV on a laptop and reported that it works. That is the first real computer; no measurements were taken there. The user asked for three changes and advice on window layouts.

- **Key presses replace the pulse line.** **Verified** in `desktop`: with no key pressed the count stands still; **115** keys typed in a terminal give exactly **115**. The strip kept counting while the window covered the wall.
- **Who can read the keyboard.** **Verified:** the desktop user cannot open `/dev/input/event0`; another account cannot read the count; the folder `/run/nerv-keys` holds one file with one number. `systemd-analyze security nerv-keys` gives **0.8 (SAFE)**, where 10 is worst.
- **Counter off.** **Verified** in a tenth machine from a temporary copy: with `nerv.keyPresses = false` the service, its folder and the strip are gone, and the rest of the wall is unchanged.
- **MAGI bars.** Their ends went 6 units into the see-through blocks. They are now cut at the outlines. **Verified** by enlarged pictures of the wall and boot menu, and by eye on the lock screen and the tall screen.
- **Test fault, not a desktop fault:** with five machines at once, `guard` asked "is it locked?" while the lock still drew its first picture, and failed. It now waits until the lock reports that it is secure, for at most 30 seconds.
- **Old-screen lines in both looks.** **Verified:** four new script checks, the key Super+Shift+L, and a picture.
- **Processor use of the wall:** **85.4%** of one core in view, **1.1%** behind a window (final run; an earlier run gave 97.2% and 1.4%). Before: 154.6% and 1.0%. The test machine has no graphics card, so numbers on a real computer will differ.
- **Lua layouts.** Read in the source of Hyprland 0.57.2: `CLuaTiledAlgorithm::resizeTarget` only calls `recalculate()` and drops the size change, and `moveTargetInDirection` swaps neighbors in a list. **Not tried** in a running desktop. The user keeps dwindle.
- **All nine machines** finished with exit code 0 on the final files. `test-desktop.sh`: **84 passed, 0 failed**, alone and beside `kali.nix`.

## 9. Pass 4, 2026-12-27: updates with one command, and repairs from an independent review

- **`nerv-update`.** **Verified** in its own machine (`-A update`), which has a normal `/etc/nixos`, `kali.nix` and the internet: the newest version is recognized; four broken downloads change nothing; a build that fails changes nothing; a good update switches, restarts the wall, keeps `configuration.nix` byte for byte and keeps own colors; files changed by hand are named and kept, and `--force` replaces them with a copy kept; a flake in Git gets new files too.
- **Faults that this machine found in the first versions of the command:** with files changed by hand it stopped without a word. Repaired before the first release.
- **A switch that fails.** The first run of that machine showed two weak points: the system list still pointed to the new system, and one service that does not start would have undone a good update. Both are repaired. **Verified** with two planted faults: a boot loader step that fails goes back to the old files and the old system; a broken service keeps the update and says so.
- **Wrong password, then typing at once.** The old lock screen then stopped showing the real state. **Reproduced** on the version before (commit `125a57b`): the check had refused (`mode` = `no`), but the screen still said PASSWORD. The password check itself was never affected. **Verified** as repaired in `guard`, which now compares what is drawn with the real state.
- **Login after a wrong password** showed the inner message "unable to send message: Connection refused" in place of WRONG PASSWORD. greetd sends it when the refused try is already gone. It was visible in the pictures of the first pass and was missed. Repaired; **verified** by picture.
- **Power off and restart** showed the start-up picture. They now have their own, 停止 and 再起動. **Verified** by pictures; the restart in one extra run of `boot`.
- **Readability.** Words on filled blocks are black below the fill line; cream on the green fill had a contrast of 1.94 to 1, black has 8.55 to 1. The clock without seconds is no longer stretched. The wall shows the computer's own name, disk names and the names of failed services.
- **Test fault, not a desktop fault:** `boot` typed the disk password after a fixed time, and failed while five machines ran at once. It now waits until the disk is open and types again if needed.
- **Test fault, not a desktop fault:** `desktop` measured the wall before the new window was open (**5.3%**, limit 5%). It now waits for the window: **71.0%** of one core in view, **0.8%** behind a window.

## 10. Pass 5, 2026-12-27: round 3, release 1 (codes, graphs, glass, alerts, power vote)

**Numbers against their official sources** (all fetched and read on 2026-12-27)

- **Verified:** 200, 401 — RFC 9110 §15.3.1 and §15.5.2. 423 — RFC 4918 §11.3.
- **Verified:** 101 `ENETUNREACH`, "Network is unreachable" — Linux `include/uapi/asm-generic/errno.h`.
- **Verified:** 203 `EXIT_EXEC` — systemd `man/systemd.exec.xml`. 128 and 129 — Git `api-error-handling.adoc`.
- **Verified:** log levels 2, 3, 4 and 6 — RFC 5424, table 2. Run levels 0 and 6 — systemd v257, `man/runlevel.xml`.
- **Verified:** "some" pressure is the share of time in which at least one task waits — Linux `accounting/psi.rst`. Sleep state `deep` is S3 — Linux `sleep-states.rst`.
- **Verified:** 記録 means "record, recording" — jisho.org. The other words were checked there on the same day, before this pass.

**The wall against the system** (machine `codes`)

- **Verified:** CODE, FILE, EX_MODE and PRIORITY equal the process list for Hyprland, `bash`, and `tail` started with `nice -n 5` (25).
- **Verified:** a secret word in the window title and behind a program name is in no output of `nerv-sense` or the wall. Control: the word was in the process list.
- **Verified:** heavy work takes over the code after about 10 seconds, MELCHIOR turns red and SYNC falls below 80; all three go back when it ends.
- **Verified:** a service with a missing program gives 203, the same number that systemd reports. `git` outside a repository gives 128; a good `git` command gives nothing.
- **Verified:** a lost network gives one alert; a network that the user switched off gives none.
- **Verified:** each advised action: log, network menu, list of large files, close a program with and without a window. None starts without the key.
- **Verified:** a password typed on the lock screen does not change the key count; three keys after it count as three.

**The power vote** (machine `vote`)

- **Verified:** each of the three objections with its planted cause; the page waits for an answer; Esc goes back; Enter skips the show (off after 3.4 s).
- **Verified:** 200 MB to a USB drive limited to 8 MB a second. The MB left were equal to the kernel's `Dirty` + `Writeback` at each sample. The time left was close: 27 s shown with 23.2 s to go, 14 with 11.6, 8 with 8.9, 3 with 3.4. After the restart the file had the same SHA-256.
- **Verified:** a drive that stops answering is named, with NO PROGRESS and a way out.
- **Verified:** with the wall stopped, *Power off* in the menu works directly.

**Measurements**

- Wall in the test machine, share of one core: **32.7%** in view, **11.8%** behind a see-through terminal, **3.2%** behind a full screen, **3.3%** with glass off (final files, machine alone). No graphics card there. One run beside other machines gave 89.8%, 54.5%, 12.7% and 14.0%: all four rose together, because the host was slow. It failed a fixed limit of 9%. The test now compares with the wall's own work in view: a full screen or glass off must need less than a quarter of it.
- Contrast, computed with the WCAG formula: black on every fill is at least **4.79** to 1; terminal text over the brightest wall parts at least **5.3** to 1.

**Final run**

- **Verified:** all eleven test machines and the `update` machine pass on the released files. `test-desktop.sh` gives 98 passed, 0 failed.
- **Verified:** the public download was refreshed from commit `0913cd6` and downloaded again. Its 97 files match the commit; only links in the four guides and logs are rewritten, as planned.

**Faults found and fixed**

- **A loop:** the pulse of a red block drew the wall 60 times a second, which made load, which kept the block red (**193.7%** of a core). The pulse now moves in the steps of the graph. Found by the measurement in `desktop`.
- **Wrong program names:** on NixOS, `cp`, `dd` and other small tools report a cut-off path (`/run/current-sy`). The code now shows the real name. Found by `vote`.
- **A stuck drive was named wrongly,** because it had not written yet. Found by `vote`.
- **By eye in the pictures:** a message covered the vote; the log window let other text shine through; words blurred while the lock was checking. All repaired.
- **Test faults, not desktop faults:** the load program filled the system log; a planted program was not found by its short name; a power-off command came from outside the desktop, where it has no right to do so.

- **A picture named real hardware:** `fastfetch` prints the processor of the host. It showed through faintly in the key-sheet picture of the earlier public versions. The test now prints no hardware names, and the pictures are new.

**Not tested:** a real fan or heat sensor (the test machine has none; the rules were tested with planted values), sleep, and two screens during the vote.

## 11. Pass 6, 2026-12-27: logo, numbers behind windows, small tools that close

- **Verified:** the emblem shows on the boot menu, the disk password page, start-up, login and lock, and turns red after a wrong password (pictures of `boot` and `guard`). `uefi` uses a picture with two colors and `logoColor = "own"`; `tall` uses `logo = null`.
- **Verified:** a photo without a clear background stops the build with a message that names `nerv.logoColor`. Control: the same photo builds with `"own"`. A PNG with spaces and brackets in its name builds too.
- **Verified:** volume, network and `btop`, started with the exact command of the bar: the same command closes them, and so does Super+Shift+Q. Esc closes volume and network. Control: Esc leaves a terminal open. **Not tested:** the Bluetooth window (the test machine has no radio).
- **Fault found by the user:** these windows have no title bar, and a second click on the icon only started the program again.
- **Fault found by eye:** with the numbers kept behind windows, the wall's code lay under the code of a new terminal. It now moves beside BALTHASAR.
- **Cost:** the wall in the test machine needs **18.9%** of one core behind a see-through terminal, before 11.8%, because the clock shows seconds there. In view 37.2%, behind a full screen 3.5%, glass off 3.8% (several machines at once).
- **Contrast, computed:** the normal terminal text keeps at least **5.3** to 1 over every part of the wall. Orange terminal text over the computer's name falls to **2.9** to 1 (amber look: **2.7** over red-alert parts). `nerv-ctl behind 40` or a higher `dim` helps.
- **SEELE facts** for the mockups: a council of 12 numbered members, of which only 01, Keel Lorenz, has a name; seven in the later films. **Search-confirmed only** (wiki.evageeks.org), fan sources.
- **Final run:** all eleven machines and `update` pass on the released files. In one run, `guard`, `large` and `tall` ran out of time while `update` built a system beside them; `guard` also read the lock's answer too early once. They pass alone. `guard` now waits for the answer instead of three fixed seconds.

## 12. Pass 7, 2026-12-27: the MAGI deliberate at login and lock

- **Verified in `guard`:** the first answer came **4.7 s** after Enter (wanted 4), the second **6.9 s** (wanted 6), the third waits 8 s. The times include the test's own delay. The number of lines grows with each wrong try, and the lock stays shut after both.
- **Verified by eye** in the pictures: the MAGI are dark at rest, the speaking block glows, earlier tries are read out with their time, the three votes come one after the other (red and green), and after a right password the MAGI move to their place on the wall. Also the debate and a refusal at login.
- **Positive control:** a planted fault in the copied drawing code (`Error: planted` in the journal) makes the blocks disappear. A wrong password is still refused, and the right one still opens the screen.
- **Verified:** with `nerv-ctl motion off` the lock opens without the wait. A killed lock stays shut.
- **Not tested:** the 12-second limit by a clock (it is one line in `kit/Trial.qml`), and real hardware.

**Faults found and fixed**

- A property named `top` stopped the new login drawing. The login fell back to the text login, as designed. Renamed.
- **Test faults:** the first planted fault was a grammar error, so nothing started at all; one check measured its own picture time as part of the wait.
- `desktop` failed once with **97.3%** of a core for the wall in view, while `guard` was started beside two other machines. Alone, on the same files: **38.1%** in view, **18.9%** behind glass, **4.4%** behind a full screen, **4.2%** with glass off. The likely cause is the busy host; it was not examined further.

**Final run:** all eleven machines and `update` pass on the released files (`desktop` and `update` alone).

**SEELE:** declined by the user; no code was written.

**Public download:** refreshed from commit `41c0c1f` and downloaded again. All files match the commit; only links in the four guides and logs are rewritten. The checksum list has no failure.

## 13. Pass 8, 2026-12-27: a hook for separate modules, and what an update changed

- **Verified:** NERV loads every `/etc/nerv-add/*.lua`. A broken file there is left out, and the file after it still works. The tests are in the log of [SEELE](../seele/verification-log.md).
- **Verified in `update`:** SEELE is renewed only if you have it. A SEELE that does not build changes nothing. A download without SEELE leaves yours alone. The end of an update names the changed programs.
- **Faults found and fixed:** the change list held store numbers and service files; it names programs only now. By reading: a list of more than 40 lines could have ended the command with an error after a good update.
- **Test fault:** the disk of the machine `update` was too small for the extra updates. The script went back to the old system correctly.
- **`desktop` must run alone.** It measures the wall. Beside other machines it failed with **12.0%** of a core behind a full screen. Alone, on the same files: **3.5%**, and 34.3% in view.
- **Run on this change:** `desktop`, `guard`, `together`, `update`. The other machines were not repeated, because their parts did not change.

## 14. Pass 9, 2026-12-28: a signal at each unlock, for modules

- **Changed:** `nerv-lock` starts `nerv-unlocked.target` after a correct password, also after the plain lock.
- **Verified:** SEELE's machines `daily` and `never` unlock nine times. The call comes when it should, so the signal works. After the plain lock it is **not tested**. `guard`, `together`, `update` and `desktop` ran again without a fault.
- **`update` tests more now:** a SEELE folder from before the call becomes the new one, and its key works at once.

## 15. Pass 10, 2026-12-28: every name stays behind a see-through terminal

- **Changed:** `kit/Wall.qml` and `kit/Magi.qml` hide nothing behind a window any more. `kit/Code.qml` cuts a long name earlier beside BALTHASAR, so that it ends before NETWORK.
- **Verified in `codes`, by measurement** ([tools/names.py](tools/names.py)): behind a terminal, dark letters fill **63%, 62% and 61%** of the word area of the three blocks. **Positive control:** on the old picture, without words, the same check gives **0%** three times and fails.
- **Verified by eye:** both looks, `behind` at 70 and 85, heavy work, a long program name, a terminal full of text. **Not pictured:** the name of a nearly full disk, HEAT and FAN (the test machine has no such readings).
- **Cost:** `desktop`, alone: **23.4%** of one core behind a terminal, before 18.9%. In view 39.7%, full screen 4.2%, glass off 3.7%.
- **Contrast, computed (orange look, `dim` 50):** the MAGI words on green reach **1.7** to 1 at `behind` 70, **2.1** at 85 and **2.5** at 100. Normal terminal text on green: 9.6, 8.0 and 6.7. Orange terminal text on green: 4.5, 3.8 and 3.2.
- **Test fault:** the first runs of `codes`, `guard` and `desktop` failed before the wall appeared. After a restart of Docker the module `kvm_intel` was not loaded, so the machines ran without `/dev/kvm`, far too slowly.
- **Run on this change:** `codes`, `guard`, `desktop`. The other machines were not repeated, because their parts did not change.
