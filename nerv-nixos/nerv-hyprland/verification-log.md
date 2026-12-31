# NERV desktop — verification log

> Working log for [README.md](README.md), [nerv/](nerv/) and PLAN.md (not in this download). Pass 1: **2026-12-26**. Pass 2: **2026-12-27** (§7, public download and NERV beside Kali). Pass 3: **2026-12-27** (§8, key presses, MAGI bars, old-screen lines). Pass 15: **2026-12-29** (§20, the new style of all screens). Pass 16: **2026-12-30** (§21, Firefox). Latest, pass 22: **2026-12-30** (§27, Scan and Listen). It records what was built, tested and measured, how, and with what result.

## Contents

1. [Method](#1-method)
2. [Results](#2-results)
3. [Measurements](#3-measurements)
4. [Faults found by the tests, and fixed](#4-faults-found-by-the-tests-and-fixed)
5. [Checks by reading or evaluation only](#5-checks-by-reading-or-evaluation-only)
6. [Open items](#6-open-items)
7. [Pass 2, 2026-12-27: NERV beside Kali, and the public download](#7-pass-2-2026-12-27-nerv-beside-kali-and-the-public-download)
8. [Pass 3, 2026-12-27: changes after the first use on a real computer](#8-pass-3-2026-12-27-changes-after-the-first-use-on-a-real-computer)
9. [Pass 4, 2026-12-27: updates with one command, and repairs from an independent review](#9-pass-4-2026-12-27-updates-with-one-command-and-repairs-from-an-independent-review)
10. [Pass 5, 2026-12-27: round 3, release 1 (codes, graphs, glass, alerts, power vote)](#10-pass-5-2026-12-27-round-3-release-1-codes-graphs-glass-alerts-power-vote)
11. [Pass 6, 2026-12-27: logo, numbers behind windows, small tools that close](#11-pass-6-2026-12-27-logo-numbers-behind-windows-small-tools-that-close)
12. [Pass 7, 2026-12-27: the MAGI deliberate at login and lock](#12-pass-7-2026-12-27-the-magi-deliberate-at-login-and-lock)
13. [Pass 8, 2026-12-27: a hook for separate modules, and what an update changed](#13-pass-8-2026-12-27-a-hook-for-separate-modules-and-what-an-update-changed)
14. [Pass 9, 2026-12-28: a signal at each unlock, for modules](#14-pass-9-2026-12-28-a-signal-at-each-unlock-for-modules)
15. [Pass 10, 2026-12-28: every name stays behind a see-through terminal](#15-pass-10-2026-12-28-every-name-stays-behind-a-see-through-terminal)
16. [Pass 11, 2026-12-28: eight repairs after a critical design review](#16-pass-11-2026-12-28-eight-repairs-after-a-critical-design-review)
17. [Pass 12, 2026-12-28: warning, red, breathing wall, no double code, unlock](#17-pass-12-2026-12-28-warning-red-breathing-wall-no-double-code-unlock)
18. [Pass 13, 2026-12-28: three frame colors, live](#18-pass-13-2026-12-28-three-frame-colors-live)
19. [Pass 14, 2026-12-28: ring of alarms, warnings on the wall, new limits, failure states, two languages](#19-pass-14-2026-12-28-ring-of-alarms-warnings-on-the-wall-new-limits-failure-states-two-languages)
20. [Pass 15, 2026-12-29: the new style of all screens, Solve, settings](#20-pass-15-2026-12-29-the-new-style-of-all-screens-solve-settings)
21. [Pass 16, 2026-12-30: Firefox](#21-pass-16-2026-12-30-firefox)
22. [Pass 17, 2026-12-30: Tape](#22-pass-17-2026-12-30-tape)
23. [Pass 18, 2026-12-30: Watch](#23-pass-18-2026-12-30-watch)
24. [Pass 19, 2026-12-30: colors for other programs, and Launch](#24-pass-19-2026-12-30-colors-for-other-programs-and-launch)
25. [Pass 20, 2026-12-30: Discord](#25-pass-20-2026-12-30-discord)
26. [Pass 21, 2026-12-30: the AI window](#26-pass-21-2026-12-30-the-ai-window)
27. [Pass 22, 2026-12-30: Scan and Listen, windows for nmap and Wireshark](#27-pass-22-2026-12-30-scan-and-listen-windows-for-nmap-and-wireshark)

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

## 16. Pass 11, 2026-12-28: eight repairs after a critical design review

The review read the pictures, the code and computed colors. The user asked for these repairs. Seven more ideas are only drawn: mockups/round-4.html (not in this download).

- **Power vote, verified in `vote`:** six quick presses of Enter do not break a refusal, and neither does Enter held for 0.6 s. Enter held for 1.8 s powers off. Before this change, the second press overruled the refusal (found by reading, not reproduced).
- **Password screens, verified in `guard`** with a German keyboard: the lock says GERMAN, Caps Lock shows and goes away again, and the login accepts the password typed on German keys. The login shows Caps Lock (by eye).
- **Fault found by reading and fixed:** the login did not know the keyboard of `services.xserver.xkb`. It always used the American one.
- **Screen sharing, verified in `codes`** with a planted video source: a strip waits, a band comes at once without the name of the program, and the strip comes after the sharing ends. **Not tested:** a real browser or OBS. A tool that copies the screen without PipeWire is not seen.
- **Bar, verified in `codes`:** a failed service no longer colors the three cells; the text behind them still counts it.
- **By eye:** FIREWALL OFF beside SHIELD, and the amber words on the key sheet.
- **SEELE's part** is in [its log](../seele/verification-log.md).
- **Test fault:** the first run of `vote` failed: MELCHIOR did not answer within 12 seconds while three other machines ran on the same computer. Alone, on the same files, it passes. The likely cause is the busy host.
- **Not tested:** real hardware, and a keyboard without a Caps Lock lamp at the login (there the lamp is the only source).
- **`desktop`, alone:** 98 checks pass. The wall takes 33.0% of one core in view, 18.6% behind glass, 3.6% behind a full screen and 4.0% with glass off. In pass 10 it was 39.7% and 23.4%, with the same drawing, so this number moves by about a fifth between runs.
- **Run on this change:** `vote`, `guard`, `codes`, `desktop`, and SEELE's `call`. The other machines were not repeated.

## 17. Pass 12, 2026-12-28: warning, red, breathing wall, no double code, unlock

The user's answers to mockups/round-4.html (not in this download), decisions 41 to 44. The open questions are drawn in mockups/round-5.html (not in this download).

- **Warning, verified in `codes`:** three busy programs on four processors make MELCHIOR yellow, not red. By eye in both looks: the striped edge.
- **Red, verified in `desktop`** with planted readings: 94% is yellow, 96% is red; 10% use with waiting programs is red; a short wait changes nothing. With real load (`codes`): eight programs on four processors are red.
- **Breathing, verified in `codes` by measurement:** the MAGI blocks have brightness **33.6** while typing and **52.9** at rest (0 to 255). An old saved `behind` of 70 becomes 85; a 70 that you choose after the update stays.
- **No double code, verified in `codes`:** a terminal that waits shows another program, and a clearly busier one takes its place.
- **Unlock, verified in `guard`:** the planned times are 4.5 s by hand, and 2.5, 4.5 and 7.5 s after 0, 30 and 120 minutes (the clock of the machine was moved). Measured until the lock was gone: 3.0, 5.3 and 8.5 s; the difference includes the test's own checks. After a wrong try, BALTHASAR votes last; a refusal starts with MELCHIOR (by eye).
- **Fault found and fixed:** the "busiest other program" was the volume display, a part of this desktop. Such parts do not count any more.
- **Not tested:** the doubt of CASPER in a machine (a new USB device); its text and order were only run outside, with invented devices. Real hardware. The three limits for waiting are a choice, not a standard.
- **Cost, `desktop` alone:** 101 checks pass. The wall takes 40.5% of one core in view, 24.3% behind glass, 5.1% behind a full screen, 4.8% with glass off. Pass 11 had 33.0% and 18.6%, pass 10 had 39.7% and 23.4%, so no clear change can be read from it.
- **Run on this change:** `guard`, `codes`, `desktop`. After its last full run, only a two-second wait before one picture was added to `codes`; that part ran again alone. The other machines were not repeated.

## 18. Pass 13, 2026-12-28: three frame colors, live

Decision 47. The two other answers of the user are drawn in mockups/round-6.html (not in this download) and wait for approval (decisions 48 and 49).

- **Verified in `desktop`:** for orange, halfway and amber, the wall, the theme link, the terminal colors, the window border and the window theme all change without a rebuild. The three colors differ. 118 checks pass. By eye: the wall in halfway.
- **Fault found and fixed:** many quick switches stopped the volume display, because systemd allows ten restarts in a minute. `nerv-ctl` now sets that count back before each wanted restart. The test does nine more switches in a row, and the display still runs.
- **Cost:** the full run gave 53.9% of one core in view, right after many switches. A quieter measurement (three times 20 seconds, two runs each) gives **33.4%** for the files before today's build (`b86cd04`) and **34.6%** for the new ones, so the wall did not become heavier in a way that this test can see.
- **Verified in `update`:** an update keeps own colors from `nerv.colors`.
- **Not tested:** the boot menu and start-up picture with `frame` set, and real hardware.
- **Mockup page, tested in a browser:** minimize, bring back, ignore, and the change by itself after 15 seconds.

## 19. Pass 14, 2026-12-28: ring of alarms, warnings on the wall, new limits, failure states, two languages

Decisions 48 to 51, drawn in mockups/round-8.html (not in this download) and approved by the user.

- **Alarms, verified in `alarms` with real key presses:** four alarms stand in a ring that turns both ways and comes back to its start. In the first five seconds a typed line with Return reaches the terminal and no alarm is minimized; after that, Return minimizes. Three rows stand in the order of minimizing, and the terminal ends above them. The last alarm, ignored, leaves the screen and the wall stays red. Solved problems take everything away. Without an answer an alarm minimizes itself after about 15 s.
- **Return is never lost:** the wall was stopped in the middle of an alarm. Return worked again after 12 to 14 s, because Hyprland itself switches the key back.
- **Swipe, by eye** in five pictures one after the other: the banner leaves to the left with its red tail.
- **Warnings, by eye** in both looks, both languages, 1920 x 1080 and 1080 x 1920: nine warnings at once, no two tags touch. Fault found and fixed: on the tall screen, four tags touched their neighbours.
- **Limits, verified in `desktop`** with planted readings: green at 74%, yellow at 75% and 89%, red at 90% and 100%; red at 10% use when programs wait; a red block alone opens no alarm. With real load (`codes`): two and a half busy programs on four processors are yellow, eight are red.
- **Failures, verified in `faults`:** a real lack of memory, a planted ext4 error and a planted line of a graphics driver each give their state and their banner. Super+A shows the report, and closing it calms the block. The rules for a wild and a growing program, and for programs in line, were run with invented numbers. **Not caught in real life:** growth, a real chip restart, and a processor that is really too hot.
- **While the screen is shared (`codes`):** yellow rows wait and come afterwards; an alarm comes at once and names no program.
- **Languages:** the live switch in `desktop`; the boot menu in Chinese in `uefi`. Words: CC-CEDICT (data of 2026-12-13, npm package cc-cedict 1.2.1) and moedict.tw. Only the word for "write" is in neither; it was search-confirmed in Chinese technical pages.
- **Too many rows:** four failed services gave four yellow rows, and these cut off the slab of a SEELE call. Now only the two newest have a row, and all rows wait during a call. Seen by eye, no test had found it.
- **Faults found and fixed on the way:** each answered alarm also came as a pop-up and covered the tags (now only in the list of messages); after a change of look the blocks kept the old yellow; "CHIP RESTARTED RESTARTED".
- **Cost, `desktop` alone:** 133 checks pass. The wall takes 31.4% of one core in view, 17.3% behind glass, 3.5% behind a full screen, 3.6% with glass off. Pass 12 had 40.5% and 24.3%, with a spread of about a fifth between runs, so it did not become heavier.
- **Cost of a moving failure state:** 134 to 142% of one core at 15 pictures a second, 60% after its first minute. The test machine draws with the processor alone; a computer with a graphics chip needs less. **That number was not measured.**
- **Run on this change:** `alarms`, `faults`, `codes`, `guard`, `desktop`, `vote`, `tall`, `boot`, `uefi`, `together` (133 checks beside `kali.nix`), `update`, and SEELE's `call` and `daily`. Not repeated: `large`, `fallback`, `f3`. After the last run of the others, only the number of yellow rows and their pause during a SEELE call changed; `alarms`, `codes`, `call` and `daily` ran again on that.
- **Not tested:** real hardware, and two screens at once.

## 20. Pass 15, 2026-12-29: the new style of all screens, Solve, settings

Decisions 52 to 59, drawn in mockups/screens.html (not in this download) (60 screens) and approved by the user. Every screen of NERV changed, so every machine ran again. Where an older section describes how a screen looks, this section replaces it.

- **Script checks:** 144 of 144 pass, alone and beside `kali.nix`.
- **After the last code changes** (start file for Hyprland, names in `nerv-update`), these ran again: `desktop`, `f3`, `update`, and SEELE's `call` and `nerv`. The other machines ran shortly before that.
- **Alarms (`alarms`, real key presses):** large, then a band, then a red row; the ring turns both ways and comes back to its start; Return belongs to the terminal in the first five seconds. **A window never moves under an alarm:** its place is compared before, during and after. A disk that gets fuller gives SECOND TIME. The reminder comes. Heat must last: with the setting at 30 s, the alarm came after 34 s, and yellow came first. Ignored alarms stay away.
- **Solve (`alarms`):** the list shows real sizes and the exact command, and nothing runs without Enter.
- **Settings (`alarms`):** a value changed with the arrow keys is the value that `nerv-ctl` gives, and it is in the file that the page names.
- **Lock (`guard`):** a wrong password never unlocks, also when one of the MAGI votes for it. Each wrong try takes longer (2.3 s, then 4.5 s in this test). The way to the desktop takes 3.7, 5.8 and 7.8 s after a short, middle and long absence. **Control:** with a planted fault in the drawing, a plain field appears and the right password opens it.
- **The lock now holds after 1.9 s; before, it needed 13 s.** Cause: the page had no size in its first moment and drew thousands of cells. The planted fault found it.
- **The MAGI talk (`codes`):** a program that takes 600 MB starts. MELCHIOR says TAIL STARTS, BALTHASAR says TAKES 648 MB, and then they are quiet.
- **Volume keys and permission window (`desktop`):** new checks. The volume is read back from the sound server, and the display comes and goes. Esc refuses a request to restart a service, a wrong password does not allow it, the right one does. **Found:** `pkexec` has no rights in NixOS 26.11, so the test sends the request over D-Bus, as programs do.
- **Cost of the wall, one core of the test machine:** 19 to 22% in view, 10 to 16% behind glass, 3% behind a full screen, 3% with glass off (six runs; one more run beside two busy machines gave 35%). Round 8 had 31.4, 17.3, 3.5 and 3.6%.
- **Cost of a moving failure picture (`faults`):** 42 to 44% of one core, 20% when calm. Round 8 had 134 to 142%.
- **Screens:** 1920 x 1080, 2560 x 1440 and 1080 x 1920. **By eye:** all of them, both looks, both languages.
- **Faults found by eye, and fixed:** on the tall screen, the words of an alarm crossed its buttons while it moved down. In the boot menu, long names were cut off on a 1024 pixel screen. Rows covered the band of a SEELE call.
- **Other faults found and fixed:** the Tab key (found by reading) at the login set the count of wrong tries back to zero. The title strip of a terminal lost its process number, because bash wrote its own title. While the screen is shared, the bar named a program; it now says only how many problems there are.
- **Open, cause not proven:** four times a key press did not arrive: twice the password at the login, once Esc, once Super+S. Each time, three test machines ran at once. It did not happen again in 24 new login pages, 21 cold starts, 24 Esc presses and 8 key presses after a reload. The likely cause is the keyboard of the test machine under load. The login test now waits for the picture of the page, and takes a picture after typing.
- **`update`, and a step from the released round 8 to this version (`48c6657`), driven by the old `nerv-update`:** two faults found. (1) The old program restarts four services in one line. One of them, `nerv-osd`, no longer existed, so **nothing** restarted and the old wall stayed. Now the name still exists and ends the old helpers; the new wall and bar come without a new login. (2) Hyprland keeps the file that it found at login, so new keys never came before the next login, in any earlier update either. Now it starts from `hypr/start.lua`, and `update` checks that a new key works at once. **In the step from round 8, the new keys and the volume keys still need one restart.**
- **Not tested:** real hardware, two real screens, real heat, a real battery that gets empty.

## 21. Pass 16, 2026-12-30: Firefox

Task 2 of PLAN-APPS.md (not in this download). Firefox **162.0** of the same nixpkgs commit. First tried in a small screen without a desktop, then in the test machine `firefox` with the complete desktop.

- **How the style gets in, settled by trial:** Firefox 162 refuses to run a loose file ("Trying to load untrusted URI") when its setup file asks for one. It accepts a folder that is registered as a Firefox style package. So `loader.cfg` registers `/etc/nerv-firefox`, starts `nerv.js` and catches every fault. The setup file normally runs with few rights; the build sets `general.config.sandbox_enabled` to false for it.
- **Private page and error pages:** a helper that runs only in these pages gives them our sheet. A website gets nothing: the test reads its style and its attributes, and both are as the site made them.
- **All checks of `firefox` pass:** one row; the start page with visited sites, the closed tab and the clock; typing finds a page of the history; arrows, Enter and the key 1; an address; the tab list by F4 and by a real mouse; `dnsNotFound` and `nssBadCert` with the right words; the private window; a new private tab that never shows the start page; `nerv-ctl look amber` in an open Firefox; Chinese words; no line of ours in `prefs.js`; an own home page that wins.
- **Broken on purpose, five times:** code that is no code, a missing part, a tab list that fails, a style sheet full of noise, and the whole folder gone. Firefox opened each time and showed a website.
- **Processor use at rest,** plain Firefox against ours, one run each, 12 s, percent of one core: start page **3.3 / 2.8**, a website just opened **22.4 / 24.2**, error page **1.1 / 1.3**. No clear difference.
- **Faults found and fixed:** a mouse that is pushed to the left edge stands on the 2-pixel border of Hyprland, outside Firefox, so the list did not open. Firefox now asks Hyprland where the mouse is, once each time it leaves to the left. **Control:** with a terminal on the left half, the mouse that passes over opens nothing. With a broken sheet, the word TABS stayed below the page.
- **Words:** 隠密 "secret; clandestine; covert; stealthy", 不能 "impossible; incapable", 警告 "warning; caution" (jisho.org). 隐秘 "secret; hidden", 通信 "to send or receive messages through telecommunications", 中断 "to break off; to interrupt", 警告 "to warn" (CC-CEDICT at mdbg.net). 通信中断 has no entry of its own; it is made of the two words. Read on 2026-12-30.
- **`nerv-update` failed at first** with this style: `cat: /etc/nixos.nerv-new/nerv/apps/firefox/loader.cfg: No such file`. A plain path in the list of setup files stays a path, and the build cannot see that folder. `"${./loader.cfg}"` copies the file into the Nix store. After that, all parts of the test `update` pass.
- **`desktop`, alone on the computer:** 144 of 144. Beside three other machines, 12 of its checks failed: the real overload of the computer added its own warning to the planted one.
- **Beside `kali.nix` (`together`):** 144 of 144.
- **Not tested:** real hardware, a profile that is years old, many add-ons, two screens, and a later Firefox. A later Firefox can move parts; then the style can leave in part or fully.

## 22. Pass 17, 2026-12-30: Tape

Task 3 of PLAN-APPS.md (not in this download). Tested in two machines, `tape` and `tape-wall`, with a virtual sound card, mpv 0.42 with its MPRIS script, and a pretend radio ([tools/pretend-radio.py](tools/pretend-radio.py)).

- **Levels against known songs:** a song made with **-12** decibels left and **-30** right shows **-12** and **-30**. A song at -0.2 shows 0. A silent song shows SILENCE and no mark on the tape.
- **Controls checked at the player itself,** not only on the screen: `playerctl` says "Paused" after Space; the radio, which has no next song, gets no such order.
- **Faults found and fixed:** the first levels were -4 and -10, one third of the true values, because Quickshell gives the cube root of the loudness. A folder that is loaded later needs a list of its files (`qmldir`); without it the wall ran and the deck was missing.
- **An older fault, found by this test:** the cover picture of each song was loaded from the address that the player names, also with a closed message panel. The pretend server got `GET /cover.png` from `gvfsd-http`, the file service that the music box of SwayNotificationCenter uses. Its setting `show-album-art` "never" did not stop this. **Control:** without the music box, the server gets nothing. So the box is left out while the deck is there.
- **All text on the wall is now plain text.** Before, Qt could read a name that contains code as a picture or as bold letters. The title `<img src=...>` shows letter by letter and loads nothing.
- **A deck with a fault on purpose:** the wall starts, and only the deck is missing.
- **The microphone sign** of the bar does not react to the level meter.
- **When it listens:** only while the window is visible and a song plays. Not when stopped, closed, or on another workspace.
- **Words:** 再生 "playback; regeneration (of video or sound)", fourth sense; 停止 "stoppage; coming to a stop; halt"; 沈黙 "silence; being silent; quiet; hush" (jisho.org). 停止 "to stop; to halt; to cease"; 寂静 "quiet" (CC-CEDICT). 播放: the dictionaries say "to broadcast; to transmit"; the Chinese manual of Apple Music heads its chapter on playing music with 播放音乐. Read on 2026-12-30. mdbg.net asks not to be read by programs; it was read once and will not be again.
- **Processor use** in percent of one core, 10 s each, in a machine without a graphics chip, where the processor draws every picture. First the wall program, then Hyprland. Deck, alone on the computer: bare wall **21 / 41**, deck plays **43 / 70**, deck stands still **8 / 18**. Song on the wall, alone: bare wall **19 / 36**, with the song **19 / 41**, 25 s after the deck closed **16 / 34**. The deck draws 20 pictures in a second only while a song plays and you see it. A real graphics chip: not measured.
- **The other machines** ran again, because the text part and the start of the wall changed: `firefox`, `codes`, `alarms`, `faults`, `guard`, `large`, `tall`, `desktop` (144 of 144), `together` (144 of 144) `vote`, `f3`, `fallback` and `update` all pass. Not run again: `boot` and `uefi`, because nothing in the boot menu or start-up picture changed.
- **Not tested:** Spotify, Bluetooth headphones, a sound card with more than two channels (the first two are shown), two screens, and real hardware.

## 23. Pass 18, 2026-12-30: Watch

Task 4 of PLAN-APPS.md (not in this download). Two test machines: `watch-files` with real film files, `watch-stream` with Firefox and a pretend film site ([tools/film-site.py](tools/film-site.py)) that writes down each key and mouse move it feels.

- **All 17 checks of `watch-files` and all 18 of `watch-stream` pass.** The site feels no mouse and no key until **S**, and nothing of our style. **Broken on purpose, three times** (code, drawing, switched off): the site keeps its mouse and keys.
- **Faults found and fixed:** a Matroska film is `video/matroska` for the system, not only `video/x-matroska`, so a double click did not open Watch. Without a graphics chip, the first kind of picture output failed; there are now two more to fall back on.
- **Not tested:** a real paid site.

## 24. Pass 19, 2026-12-30: colors for other programs, and Launch

Tasks 5 and 7.

- **Colors,** machine `colors`: btop, yazi, lazygit, Neovim, VSCodium, GNOME Text Editor (GTK 4) and qpwgraph (Qt), checked by eye in both looks. **By reading only:** Obsidian, and the file for a VS Code that NixOS does not set up.
- **Faults found and fixed:** lazygit does not start if a settings file that it was told to read is missing. A Qt program stayed white until it could find the list of window settings.
- **Launch,** machine `launch`, **12 of 12:** a pretend Steam and five entries. The tools of Steam are left out; a half-loaded and a damaged game cannot start; Steam gets exactly one order; the game survives a restart of the wall; the checksums of all files of Steam are unchanged.
- **Fault found and fixed:** **Esc** did not close the window, because a name in the drawing pointed to itself. "No reading" for heat was green; it is now neutral.
- **Not tested:** the real Steam, and games that open a start window of their own first.

## 25. Pass 20, 2026-12-30: Discord

Task 6. Documents read on 2026-12-30: `https://docs.discord.com/developers/topics/rpc` and `/topics/oauth2`.

- **Machine `discord`, 21 of 21,** with a pretend Discord ([tools/pretend-discord.py](tools/pretend-discord.py)) that also answers for `discord.com` inside the machine. Only addresses of Discord are asked. The secret stands in no file and in no log.
- **A mute lasts only as long as the link:** the documents say that Discord takes the voice settings of an app back when it leaves. So the helper stays while you are muted. The test proves it with a hidden window.
- **Open:** whether the real Discord accepts a private application. The scope page keeps `rpc` for "approved partners"; the RPC page allows 50 testers. The documents also say that the text of messages can be empty without a special permission (MESSAGE_CONTENT).

## 26. Pass 21, 2026-12-30: the AI window

Task 8, for any provider (user, 2026-12-30).

- **The helper alone** ([tools/ai-bench.py](tools/ai-bench.py)): the interface `/chat/completions`, the interface of Anthropic, and the **real program Claude Code 2.1.331**, each against pretend servers ([tools/pretend-ai.py](tools/pretend-ai.py)). All checks pass for all three: a change and a command ask first, a No stops them, a hidden file and a link that leads out of the folder ask, Stop ends everything that was started, each provider gets only its own key.
- **Machine `ai`,** with real keys: a key that comes too early does not answer; a long command needs its end on the screen; the work goes on while the wall restarts; keys stand in no file; talks are readable only for the owner.
- **Faults found and fixed by the machine test:** the text line took **Enter** for itself, so nothing was ever sent. The large first word stayed over the talk. Unchanged lines in a change looked almost like deleted ones.
- **Fault found by reading, fixed, and now a check of the helper test:** a talk in a folder above the home folder, such as `/home`, could read the whole home folder without a question.
- **Faults found and fixed by the helper test:** the size of a model's memory was not asked again after a change of the model. The cost of Claude Code was added up twice, because it reports the sum of the whole session.
- **Addresses, read at the source on 2026-12-30:** OpenAI, Google Gemini, Mistral, Groq, OpenRouter, DeepSeek, xAI (`api.grok.com`; the pages of docs.x.ai now lead to docs.grok.com), Together AI, Ollama, Microsoft Azure, Amazon Bedrock (`bedrock-mantle`). **Not stated on the pages read:** a list of models at OpenAI, Groq, xAI and Azure. If a provider gives no list, you type the name.
- **Payment (user question, 2026-12-30):** read `https://code.claude.com/docs/en/authentication`, `/costs`, `/headless`, `/legal-and-compliance` and `/agent-sdk/overview`. `ANTHROPIC_API_KEY` stands above the sign-in of a plan, and is "always used when present" without a terminal. So the helper takes it out of the environment; the helper test proves with the real Claude Code that the sign-in is used and the key is not. The amount that Claude Code reports is an estimate, and the window now says so. **Not stated there:** whether work through the Agent SDK counts against a plan like work in the terminal.
- **Not tested:** any real provider, any real key and any real sign-in.
- **Words** of passes 19 to 21: 発進, 通話, 対話 (jisho.org); 发射, 通话, 对话 (CC-CEDICT). Read on 2026-12-30.

### Codex, 2026-12-30

- **The real program Codex 0.171.0** against a pretend server, through its own `codex app-server`: the same checks as for Claude Code all pass. In addition: a forgotten `OPENAI_API_KEY` does not reach it, it gives its list of models, and without a sign-in the window says what to do.
- **Reading without a question:** Codex asks before each command, also before `cat`. The helper answers for you only if the command can do nothing but read, inside the folder. Checked with 12 plain commands, 34 trick commands and 12 places that need a question. **Fault found by reading, before the first run:** `rg --pre=PROGRAM` starts a program and was taken for reading. It is now one of the trick commands.
- **A strange folder** with its own `.codex/config.toml` ("never ask") and `.codex/rules` changes nothing: the window still asks. **Control:** the same rule in your own `~/.codex/rules` counts, so the check can fail.
- **Gemini:** `https://geminicli.com/docs/resources/tos-privacy` calls the use of the Gemini CLI sign-in by other software a violation of the terms. So there is only the way with a key.
- **Not stated on the pages of OpenAI that were read:** whether work through another window counts against a ChatGPT plan in the same way. They call `app-server` the interface for "rich clients". **Not tested:** a real sign-in, and a folder that you told Codex to trust.

### The list of essentials, 2026-12-30

- **[nerv-essentials.nix](nerv-essentials.nix)** beside NERV on NixOS 26.11: no failed condition, no warning, no new open port. 479 MB to download and 2.4 GB unpacked; no program is compiled.
- **Machine `essentials`,** all checks pass: all programs start; traffic is captured and virtual machines are listed without a password; `podman` works without administrator rights; `restic` makes a backup and brings it back; no service failed. **Controls:** a missing program fails, and a user without the two groups may do neither.
- **Found by reading the settings and the help pages, and switched off:** the daily question of `fwupd` for new firmware, the usage reports of `gh`, `trivy` and `semgrep`, and their questions for new versions. Checked: no timer and the settings are there. **Not measured:** the network traffic of each program.
- **Not tested:** a real firmware update, and a real guest system in `virt-manager`.

### Colors for the essentials, 2026-12-30

- **Machine `styles`,** all checks pass, and each picture was looked at: micro, mitmproxy, Wireshark, KeePassXC, virt-manager, Claude Code, Codex, git and the text programs, in both looks. A color scheme of your own in micro and a palette of your own in mitmproxy win.
- **Formats read at the source:** `https://code.claude.com/docs/en/terminal-config` (themes of Claude Code), the page of micro about colors, the palette file of mitmproxy 12.3.1, the settings that Wireshark 4.6.10 lists by itself. **Not in the documents of Codex that were read:** the folder for own themes; it was found in the program itself, and the picture shows that it works.
- **Fault found by the pictures:** Codex asked the internet for a new version at its start. The list of essentials now switches that off. **Control:** Codex 0.171.0 started twice in a new folder; it asked with its own settings, and did not ask with ours.
- **Not possible:** the blue marks and the gray boxes of Codex have no setting.

### Gemini and Zenmap in the list, 2026-12-30

- **Added:** `gemini-cli-bin` 0.68.0 and `zenmap` 7.991: 42 MB more to download, 236 MB more on disk. `git` was in the list before.
- **Fault found by the picture:** Gemini refuses each settings file that is a link into the Nix store ("Directory '/nix/store' is writable by group or others"). So the switches for reports and self-updates did nothing. Both files are now real files in `/etc`. **Control:** the check that looks for this refusal fails on a file in the store.
- **Consequence:** the colors of Gemini follow the look of `configuration.nix`, not a change of the look while you work.
- **Read at the source:** `https://geminicli.com`: "Unpaid tier and Google One users: Gemini CLI was replaced by Antigravity CLI on June 18th, 2026." A key goes on working. **Not tested:** a real key.
- **Drawing only, not built:** mockups/scan.html (not in this download), a window of our own for `nmap`. Its numbers are invented. 走査 "scan; scanning" (jisho.org). The same for mockups/shark.html (not in this download), a window for Wireshark with lessons: 通信 "correspondence; communication; transmission" (jisho.org, 2026-12-30).

### The list beside kali.nix, 2026-12-30

- **Fault (found by the user):** both files set `programs.wireshark.package`, and NixOS stops: "defined multiple times while it's expected to be unique". The two files had never been tested together.
- **Now:** the list asks if `kali.nix` is in use and leaves the shared programs to it. Evaluated beside `kali.nix` with only the group `top10`, and with all groups: no error, and `nmap`, `zenmap`, `mitmproxy`, `trivy`, `keepassxc` stand there once. **Control:** the old file fails with the error above.

### All machines again, with the parts of passes 18 to 21

- **Pass:** `ai` (22 checks), `alarms`, `boot`, `uefi`, `codes`, `desktop` (144), `discord` (21), `f3`, `fallback`, `faults`, `firefox` (29), `guard`, `large`, `launch` (12), `tall`, `tape` (17), `tape-wall` (20), `together` (144 of the desktop; the five known lines of Kali tools that this machine does not install), `vote`, and `update` with all of its 17 cases. Not run again: `colors`, `watch-files` and `watch-stream`, which passed earlier on the same day.
- **Fault found and fixed:** the violet of the Discord call stood in the drawing. It is now the list `stone` in both theme files, so `nerv.colors` can change it.
- **`faults` failed once** at its processor limit (56.5% of one core, limit 55.2%) while the helper test of the AI window ran on the same computer. Alone: 45.5%, limit 49.1%.
- **`desktop` failed once** with 8.2% of one core for the wall behind a full screen, beside another machine. Measured again alone, 24 times 4 seconds: **2.2 to 3.2%**. In view 20 to 25%. The complete `desktop` alone then passed: 19.8% in view, 10.9% behind glass, 2.9% behind a full screen, 2.9% with glass off.

## 27. Pass 22, 2026-12-30: Scan and Listen, windows for nmap and Wireshark

### Programs and words

- **Used:** `nmap` 7.991 and Wireshark 4.6 of NixOS 26.11, both unchanged. Scan reads the XML answer of `nmap`; Listen reads `tshark`.
- **Words:** 走査 "scan; scanning", 通信 "correspondence; communication; transmission" (jisho.org). 扫描 "to scan" (CC-CEDICT, npm package cc-cedict 1.2.1). 通信: see pass 16.
- **250 000 filter words:** `tshark -G fields` lists **269 527** of them.

### The helpers alone, in a container

- **Listen, all checks pass:** partners, names, locks; each of the 40 commands is understood, and all are counted in one walk of 0.1 s; 86 ready filters taken from the packets find their packet; each lesson takes the right answer and refuses a wrong one; another filter with the same result counts too; live listening with program names; nothing stays.
- **Scan:** a network in two steps, a refused `-iL`, a new door marked as new and a closed one as gone, results readable only for the user, `forget` deletes them.
- **Faults found and fixed:** `tshark` writes *SSL* on a piece that it did not recognize, and the first version called that *locked*. A value that Wireshark keeps as text but that looks like a number gave a filter with an error (`http.content_length_header`).

### Machines `scan` and `listen`

- **`scan`, all 9 checks pass:** nothing runs by itself; an option in place of an address is refused; both doors found; no `nmap` without the password; with it, the program behind the door is named; the closed door is known; results have the rights 600; Esc stops `nmap` also with administrator rights.
- **`listen`, all 11 checks pass:** listening without a password; a plain word finds the command with its number; the packets show while it listens; F; the real Wireshark opens; a wrong and a right answer; after closing, no listener and no record.
- **Fault found, letters:** after a scan, the letters still went into the hidden address line, so **N** did nothing. Fixed in both windows.
- **Fault found, password:** NixOS 26.11 switches `pkexec` off by default ("pkexec must be setuid root"). Scan now uses `run0`, which asks through the same window of the desktop. The instruction of the AI window named `pkexec` too, and now names `run0`.
- **Fault found, Esc:** the first version closed only its own side, and `nmap` with administrator rights went on. Now `nmap` hangs on a line to the window: when the window ends for any reason, `nmap` stops.
- **Fault found, key of Listen:** `listen` is also a command word of Quickshell, so the key did nothing. The address inside is now `wire`.
- **Fault found, W:** Wireshark was started as a child of the wall and did not open. It is now a program of its own, and stays when the wall restarts.
- **Fault found, own computer:** a scan of your own computer showed open doors only as a number at the side. *YOU* now shows them, red if one is risky, and opens like any device.

- **Machine `desktop` again,** because shared files changed: passes. The wall takes 20.6% of one core in view and 3.1% behind a full screen.
- **The AI helper again** ([tools/ai-bench.py](tools/ai-bench.py)): all 43 checks pass.
- **Beside `kali.nix` and the list of essentials:** evaluated with the Kali tools on and off; no failed condition, one Wireshark, both windows there.

- **Fault found by the user after the release:** `nerv-update` said "The download is not complete. Nothing was changed." The list `files.sha256` held a wrong value for `practice.pcap`, because [tools/manifest.py](tools/manifest.py) changed line endings in it as if it were text. Only the list was wrong. The comparison after the release did not check the list. Now `publish.py` compares each file with it; **control:** it refuses the faulty package.

### Not tested

- A real home network with other devices, a real Wi-Fi card, a large company network, and nmap scripts that ask questions.
- The pictures of Scan with other devices during the build used invented devices. The pictures of Listen in the README show the practice record.
