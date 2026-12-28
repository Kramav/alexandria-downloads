# SEELE — verification log

> Working log for [README.md](GUIDE.md) and PLAN.md (not in this download). Pass 1: **2026-12-27**. It records what was built and tested, how, and with what result.

## 1. Method

- **Virtual machines** with NixOS 26.11 (nixpkgs commit `a70507a`), run by tools/vm-test.nix (not in this download). `alone` has no NERV, `nerv` has it. NERV's machine `update` tests the update.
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

## 3. Faults found by the tests or by eye, and fixed

- **A false ALL CLEAR.** SEELE asked the journal from a rounded second. A service that failed less than half a second after `seele done` was lost. The old code fails the new test in its first round; the new code finds 12 of 12.
- The first appointment was a solid red box, which is the look of an alert. It is a normal message now.
- As a normal message, it first disappeared after 8 seconds: NERV's message program reads "no time" as "the usual time" (read in its source, `notification.vala`). It now asks for 20 days.
- The first hearing said that an older version "was deleted", also when there never was one.
- The list of new packages held parts of the settings, such as service files.
- **Test faults:** a planted service lost a race; a control searched a journal that the test itself had emptied; a new system was compared with one that already contained it.

## 4. By reading only

- The two message codes for crashes and failed services: from systemd's own message list (version 262).
- **Search-confirmed only:** nothing in the guide rests on a search.

## 5. Open items

- Real hardware, a real screen share, and several people on one computer.
- A disk of type `zfs`, and Home Manager. The code covers them, no test does.
