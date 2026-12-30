# SEELE — verification log

> Working log for [README.md](GUIDE.md) and PLAN.md (not in this download). Pass 1: **2026-12-27**. Pass 2, the call on the screen: **2026-12-28**, section 3d. Pass 3, the new style: **2026-12-29**, section 3e. It records what was built and tested, how, and with what result.

## 1. Method

- **Virtual machines** with NixOS 26.11 (nixpkgs commit `a70507a`), run by tools/vm-test.nix (not in this download). `alone` has no NERV, all others have it. NERV's machine `update` tests the update.
- **Pictures** were read by eye: the report, the key sheet, the appointment, and every scene of the mockup.

## 2. Results

**Without NERV (`alone`)**

- **Verified, planted causes:** a program that crashed three times, a system service and a user service that failed and then recovered, 1.5 GB of new data, a new autostart file, a new service and a new package. All seven appear, in the right order.
- **Verified:** the self-test in section 7 of the guide, word for word, except the appointment (that is in `nerv`).
- **Verified, "clear":** right after `seele done` the report says ALL CLEAR. 300 MB of new data keep it clear.
- **Verified, not clear:** a journal that starts later gives "partly clear". A user without the right to read it, and a computer that records no crashes, give "not readable". A damaged save file gives a first hearing.
- **Verified:** looking saves nothing; the save file stays the same byte for byte.
- **Verified:** a secret word in the arguments of the crashed program never appears. **Control:** the system journal does hold that word.

**Beside NERV (`nerv`)**

- **Verified:** Super+S opens the report, Esc saves nothing, Enter marks it as read. The key sheet lists the key.
- **Verified:** a broken file in `/etc/nerv-add` stops neither the desktop nor the file after it.
- **Verified:** an appointment comes on time and stays longer than a normal message. It waits for the lock screen, a full screen and a shared screen, and comes afterwards. It survives a restart. One that was missed opens the next hearing.
- **How "shared" was tested:** with a planted video source in PipeWire. A real screen share in a real call was **not tested**.

**Own emblem:** the default, an SVG, and a photo with `"own"` build. A photo without a clear background stops the build with a clear message.

**Public downloads:** `seele` was made and `nerv-nixos` refreshed from commit `455ead8`, then both were downloaded again. All files match; only links in the guides and logs are rewritten.

## 3. Faults found by the tests or by eye, and fixed

- **A false ALL CLEAR.** SEELE asked the journal from a rounded second. A service that failed less than half a second after `seele done` was lost. The old code fails the new test in its first round; the new code finds 12 of 12.
- The first appointment was a solid red box, which is the look of an alert. It is a normal message now.
- As a normal message, it first disappeared after 8 seconds: NERV's message program reads "no time" as "the usual time" (read in its source, `notification.vala`). It now asks for 20 days.
- The first hearing said that an older version "was deleted", also when there never was one.
- The list of new packages held parts of the settings, such as service files.
- **Test faults:** a planted service lost a race; a control searched a journal that the test itself had emptied; a new system was compared with one that already contained it.

## 3b. Second mockup and review of the show (2026-12-28)

- **Method:** one critical review by an agent, then its main claims checked again by the builder in the subtitle scripts and in one film picture.
- **Checked twice:** in TV episode 20 the committee names NERV's losses one after another, and Keel leads. "The promised time has come" stands in three translations of The End of Evangelion. A translator's note there names 12 stones in a ring around Gendo and Fuyutsuki, which "appear" and "disappear". "All is well now" is said by 01 in Evangelion 3.0 *(one fan translation)*.
- **Seen in the user's picture:** the places 04 to 10 in a ring, and none that shows 01 near the camera. "The camera stands at 01" is our reading of it.
- **By the agent only:** the stones first appear in episode 21, the Rebuild council has seven members, 15 stones in the director's cut of episode 24.
- **Not checked:** the comic, and any picture for the meaning of SELECTED.
- **Mockup tested** in Edge: six scenes, both letter styles, an own emblem, the opening, all keys in real time, a phone width. No page errors.
- **Faults found and fixed:** outer slabs cut off; a fading slab lost its depth; at Enter the stone went out before its letters.

## 3c. Third mockup, the call (2026-12-28)

- **Method:** two agents wrote separate proposals, attacked each other's, and signed one design: CALL-DESIGN.md (not in this download).
- **Mockup tested** in Edge in real time, seven runs: answer, opening, choose, closer, mark as read, hang up, appointment, failed save, both alerts, both looks, a computer without NERV, a phone width. No page errors.
- **The desktop in it** is a real picture from the NERV test machine. The alerts are drawn after `wall.qml`.

## 3d. The call, built (2026-12-28)

Programs: Quickshell 0.3.2, Qt 6.12.1, Hyprland 0.57.2. Where section 2 says that Super+S opens a window with text, or that an appointment is a message, this section replaces it.

- **Verified, `call`:** the key opens the call. Any key shows everything at once and saves nothing. The arrow keys choose and go closer; they stop at the last slab. Esc saves nothing, Enter saves. Three planted failures, 1.5 GB of data and a new autostart file give five slabs with the right sentences. Then ALL CLEAR.
- **Verified, faults:** a folder that takes no data gives "NOT SAVED" with the reason. A planted fault in the drawing gives the text report. A second press of the key opens no second call. While NERV's large alert shows, Enter does nothing.
- **Verified, looks:** orange, amber, and no motion. All scenes on 1920 x 1080, 1920 x 1200 and 1360 x 768 were read by eye.
- **Verified, `nerv` and `waits`:** an appointment comes on time as a strip, takes no keys, stays until it is answered, and comes back after Esc in the opening. It waits for the lock, a full screen and a shared screen. It survives a restart.
- **Verified, `daily` and `never`:** a failure during the lock gives one call after the unlock. **Controls, no call:** nothing new, a second time on one day, only old findings on the next day, a full screen, `calls = false`. With `calls = true` again, it calls.
- **Verified, `update`:** `nerv-update` turns an old SEELE folder without `shell` and `font` into the new one, and Super+S opens the call without a new login.
- **Faults found and fixed:** the page did not load, because one name is reserved by Qt. Thin letters broke up under the camera. "NOT KNOWN YET" was cut off. A failed save showed the words of the programming language. One word stood alone in a second line. An alert could cover the strip for its whole life; the strip now waits.
- **Fault of the test tool:** at 1366 x 768 the emulator's own screenshots are skewed, NERV's bar too. So 1360 x 768 was used.
- **Public downloads** `seele` and `nerv-nixos` updated from commit `9b56de9` and downloaded again: the module, the pictures and NERV's files are the same byte for byte.
- **Afterwards (same day), asked by the user:** each sentence of a subtitle starts with a capital letter, also when it starts with a program name. `call` checks every sentence. The text report keeps the exact names. Both public downloads were updated from commit `4fb686b` and downloaded again: the module, `call.png` and the NERV files are the same byte for byte.
- **After a critical review (same day):** the key says "Mark all as read", because Enter always marked every finding. Messages of other programs wait during the call. `call` checks that they wait, and that they come back afterwards. **Not tested:** a call page that is killed; the messages must come back then too, by reading.
- **Two languages (2026-12-28):** the large words follow `nerv-ctl script`. `call` and `daily` pass, and the Chinese call was looked at. The yellow and red rows of NERV wait while a call is on the screen.
- **Not tested:** a real graphics chip, two screens, a scaled screen, Sway and Niri.

## 3e. The new style of the call (2026-12-29)

Decisions 28 to 33. Drawn in NERV's screens.html (not in this download) and approved by the user. Where section 3d describes how the call looks, this section replaces it.

- **All eight machines ran again:** `call`, `daily`, `nerv`, `waits`, `never`, `alone`, `tall` and `small`. The checks of section 3d still pass: keys, sentences, planted failures, "NOT SAVED", appointments, the pause for lock, full screen and shared screen, and the controls where no call may come.
- **New check (`nerv`):** NERV's settings page switches the calls of SEELE off and on again, and `seele calls` gives the same answer. A wrong word is refused.
- **By eye only:** a second stone speaks and gives the time at which it read its fact. **By reading only:** `seele motion on|off|start`; the picture without motion was tested through `nerv-ctl motion off`.
- **Logos (`logos`):** an SVG and a photo with its own colors build. **Control:** a photo without a clear background stops the build with a sentence that says what to do.
- **By eye:** every scene at 1920 x 1080, 1920 x 1200 and 1360 x 768, in orange, amber, without motion, and in Chinese.
- **Found by eye, and fixed:** NERV's yellow and red rows covered the band of a call. They now stand above it.
- **Not tested:** real hardware, two screens, Sway and Niri.

## 4. By reading only

- The two message codes for crashes and failed services: from systemd's own message list (version 262).
- **Search-confirmed only:** nothing in the guide rests on a search.

## 5. Open items

- Real hardware, a real screen share, and several people on one computer.
- A disk of type `zfs`, and Home Manager. The code covers them, no test does.
