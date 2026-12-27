# NixOS as a Kali-style security workstation, in one config file (build guide)

> **Takeaway:** copy one file, [config/kali.nix](config/kali.nix), next to your NixOS configuration, add **two lines**, and rebuild. You get **256 packages in 14 groups**, with the parts that usually break on NixOS already wired: packet capture without root, the Metasploit database, `/usr/share/wordlists`, `#!/bin/bash` scripts and downloaded binaries. It covers **74%** of the tools in Kali's default install by name. A real Kali container, one command away, covers the rest.

> **Scope.** For NixOS **26.11** on **x86_64**. It works on a machine you already run, in a virtual machine, or as a live USB stick. Installing NixOS itself is in nixos-hyprland-rice-guide.md (not in this download).

> **Permission first.** Use these tools only on systems you own, or that you have **written permission** to test. Scanning or attacking anything else is a crime in most countries. §8 gives you legal targets.

> **Sourcing note (as of 2026-12-26).** **Built and run:** `config/kali.nix` with every group on was built from NixOS 26.11 (commit `a70507a`, 23 Dec 2026), booted **as a container**, and passed all 17 checks in §7. **Only evaluated, not built or booted:** the Xfce desktop, the GPU settings, `virtualMachines`, the virtual machine (§6.2) and the live image (§6.3). **Not tested at all:** Wi-Fi, Bluetooth, radio and USB hardware, and the Kali container (§6.4). The cloud tools were started, but **never used on a real cloud account**. **Live-fetched:** Kali's metapackage list and install sizes, the Kali and Parrot 7.5 package indexes, NixOS 26.11 release notes and announcement, the Distrobox compatibility page, the wiki's *Nix-ld* page, and a Wi-Fi adapter list. Items marked *(placeholder — unverified)* are from general knowledge. Details: [verification-log.md](verification-log.md).

## Contents

1. [What you're recreating](#1-what-youre-recreating)
2. [Difficulty · time · cost](#2-difficulty--time--cost)
3. [Parts and rough cost](#3-parts-and-rough-cost)
4. [Build options (A / B / C)](#4-build-options-a--b--c)
5. [How it works](#5-how-it-works)
6. [Build](#6-build)
7. [Test it](#7-test-it)
8. [Safety and legal practice targets](#8-safety-and-legal-practice-targets)
9. [Everyday use, coming from Kali](#9-everyday-use-coming-from-kali)
10. [What Kali has that this does not](#10-what-kali-has-that-this-does-not)
11. [Troubleshooting](#11-troubleshooting)
12. [What it unlocks](#12-what-it-unlocks)
13. [Further reading](#13-further-reading)

## 1. What you're recreating

Kali Linux is a Debian-based system for penetration testing and security auditing. Its value is mostly two things: a large set of tools that are already installed, and a system set up so they work.

This guide rebuilds both as **one readable text file**. That changes what you can do with it:

- **You can read your whole toolbox.** Every tool is a word in a list, grouped by purpose.
- **You can undo anything.** Each rebuild is a new entry in the boot menu. If an update breaks a tool the night before an exam or a job, boot yesterday's system.
- **You can copy it.** The same file gives the same toolbox on a laptop, a virtual machine and a USB stick.
- **Removing is clean.** Delete a word and rebuild; the tool leaves the system.

**When to use Kali instead.** Kali is the better choice if you are new to Linux *and* new to security, if a course or exam supplies a Kali image, or if you need a tool from §10 every day. Most tutorials assume Kali's paths and `apt`.

## 2. Difficulty · time · cost

**Difficulty:** beginner–intermediate. You edit two text files. · **Time:** about **10 min** of work, plus the download · **Cost:** **free**; a Wi-Fi adapter is optional

**Size of the full set, measured without a desktop on 2026-12-26:** about **8 GiB** to download and **26.3 GiB** on disk. The `cloud` and `privacy` groups and ten smaller additions are about **5 GiB** of that; leave groups out with `kali.toolsets` to save space. For comparison, Kali lists its default install with Xfce at **13 GB** (Kali's own figures, for release 2024.1).

## 3. Parts and rough cost

**A computer or virtual machine running NixOS 26.11** · 1 · Options: A, B
**x86_64** processor. **60 GB** of disk leaves room for the tools and several undo points. **8 GB** of memory is comfortable; Ghidra, Burp Suite and virtual machines want **16 GB** *(memory and disk advice: placeholder — unverified)*.
Buy: free download from `https://nixos.org/download`
> NixOS 26.05 stops getting security updates after **31 December 2026**. Upgrade before you start.

**USB stick, 16 GB or more** · 0–1 · Options: C
Holds the live image. The size is an estimate, because the image was not built for this guide *(placeholder — unverified)*.
Buy: any USB 3 stick from a known brand

**USB Wi-Fi adapter with monitor mode** · 0–1 · Options: A, B, C
Only for testing Wi-Fi. Many built-in cards cannot capture other devices' traffic or inject packets. Look for a chip with a driver inside the Linux kernel: **MT7612U** is the safe choice. **RTL8812AU** also works without an extra driver from kernel **6.14**, and NixOS 26.11 ships kernel 7.3.
Buy: search "MT7612U USB adapter"; ALFA AWUS036ACM and Panda PAU0D use it
> Buy by **chip**, not by model name. Makers change the chip inside a product without renaming it. In a virtual machine, the adapter must be passed through to the guest.

## 4. Build options (A / B / C)

- **A — simplest: add it to the NixOS you have.** One file and two lines (§6.1). Your desktop stays as it is. **Start here.**
- **B — safer: try it in a throwaway virtual machine.** One command, and nothing on your system changes (§6.2). Any Linux machine with Nix and flakes can do this.
- **C — closest to Kali: a live USB stick with the Xfce desktop** (§6.3). It boots on any PC and forgets everything at power-off.

Add the **Kali container** (§6.4) to any of them when you need a tool that NixOS does not have.

## 5. How it works

`kali.nix` has three parts, in the order you are likely to touch them.

**Part 1: the tools.** Fourteen lists. This is the part to edit:

| Group          | What it is for                           | Examples                      |
|----------------|------------------------------------------|-------------------------------|
| `top10`        | Kali's official top 10                   | nmap, Burp Suite, Metasploit  |
| `recon`        | Find hosts, names, services              | masscan, amass, theHarvester  |
| `web`          | Web applications                         | ffuf, nuclei, ZAP             |
| `passwords`    | Guess and crack passwords                | hashcat, medusa, cewl         |
| `windows`      | Windows networks, Active Directory       | impacket, certipy, evil-winrm |
| `exploitation` | Exploits, tunnels, pivoting              | searchsploit, chisel, ligolo  |
| `sniffing`     | Watch and alter traffic                  | bettercap, mitmproxy, tcpdump |
| `wireless`     | Wi-Fi and Bluetooth                      | wifite2, kismet, hcxtools     |
| `reversing`    | Take programs apart                      | Ghidra, radare2, jadx         |
| `forensics`    | Recover and examine evidence             | Autopsy, Volatility 3, YARA   |
| `hardware`     | Radio, RFID, chips, serial               | Proxmark3, gqrx, flashrom     |
| `cloud`        | Cloud accounts, containers, leaked keys  | Prowler, Pacu, TruffleHog     |
| `privacy`      | Tor, cleaning files                      | Tor Browser, mat2, OnionShare |
| `everyday`     | Helpers                                  | git, tmux, jq, openvpn        |

**Part 2: the switches.** You set these from your own configuration, so you never have to edit the file to use it:

- `kali.user`: your login name. **Required.**
- `kali.toolsets`: which groups to install. Default: all.
- `kali.desktop`: `"none"` keeps yours, `"xfce"` installs Kali's default desktop. Default: `"none"`.
- `kali.gpu`: what hashcat computes on: `"cpu"`, `"intel"`, `"amd"` or `"nvidia"`. Default: `"cpu"`.
- `kali.prompt`: Zsh with Kali's two-line prompt. Default: `true`.
- `kali.containers`: Podman and Distrobox. Default: `true`.
- `kali.virtualMachines`: KVM and virt-manager. Default: `false`.
- `kali.extraTools`: more packages, without editing Part 1. Default: none.

**Part 3: the wiring.** Installing the packages is the easy half. These are the reasons a plain package list does not behave like Kali:

- **Capture rights.** Nix packages cannot carry special permissions. The NixOS Wireshark module makes a wrapper for `dumpcap` that members of the `wireshark` group can run. Without it, Wireshark shows no interfaces.
- **Licenses.** NixOS refuses non-free software unless you name it. The file names exactly three: Burp Suite, WPScan and Volatility 3.
- **Metasploit's database.** `msfdb init` expects Debian. The file starts PostgreSQL, makes a database for your user, and points Metasploit at it with `MSF_DATABASE_CONFIG`.
- **Paths.** NixOS has almost nothing in `/usr/share`, `/bin` or `/usr/bin`. The file links the wordlists to `/usr/share/wordlists`. It turns on **envfs**, so scripts that begin `#!/bin/bash` run, and **nix-ld**, so downloaded Linux binaries find a loader.
- **`/etc/hosts`.** It is normally a read-only link. Lab platforms ask you to add names to it, so the file makes it a normal file. Your edits last **until the next rebuild or reboot**. Put permanent names in your configuration: `networking.hosts."10.10.10.10" = [ "lab.htb" ];`
- **Tor.** The file sets up Tor as a proxy for this computer only and does **not** start it at boot, because connecting to Tor is visible to your network. §9 shows how to use it.
- **Python libraries.** `python3` on NixOS sees only the libraries it was built with. `pythonLibraries` in Part 1 lists them.

**Same name, different program.** Do not add a Kali name without looking it up. In the NixOS package set, `hydra` is NixOS's build server (the password tool is `thc-hydra`), `spike` is a processor simulator, `faraday` is a Bitcoin Lightning tool, `hayabusa` is a system-info banner and `havoc` is a terminal. None is the security tool of that name. Read the description at `https://search.nixos.org` first.

## 6. Build

**Get the files** on the NixOS computer, with no Git and no account. Run this as your normal user, from any folder. It makes the folder `~/nerv-nixos` (`~` is your home folder):

```bash
curl -L https://github.com/Kramav/alexandria-downloads/releases/download/nerv-nixos/nerv-nixos.tar.gz | tar xz -C ~
```

The guide you read now is `~/nerv-nixos/nixos-kali-workstation/README.md` there. The download also holds a desktop, NERV, which you can ignore.

**Folders.** Every command below gives its full path, so it works from any folder. `~/nerv-nixos` is the download. `/etc/nixos` is the configuration of your system; if you keep yours somewhere else, use that folder instead.

### 6.1 Option A: add it to your NixOS

1. Copy the file into place:
   ```bash
   sudo cp ~/nerv-nixos/nixos-kali-workstation/config/kali.nix /etc/nixos/kali.nix
   ```
2. Open your configuration:
   ```bash
   sudo nano /etc/nixos/configuration.nix
   ```
3. Add `./kali.nix` to the `imports` list that is already there. `./` means "in the same folder as this file", so type it exactly like this:
   ```nix
   imports = [
     ./hardware-configuration.nix
     ./kali.nix
   ];
   ```
4. Add this line inside the main `{ ... }` block. Use **your** login name; `whoami` prints it:
   ```nix
   kali = { enable = true; user = "alex"; };
   ```
   For a smaller first build, or other choices, use the long form instead:
   ```nix
   kali = {
     enable = true;
     user = "alex";
     toolsets = [ "top10" "recon" "web" "passwords" "everyday" ];
     gpu = "cpu";
   };
   ```
5. Rebuild:
   ```bash
   sudo nixos-rebuild switch
   ```
   If your configuration is a **flake** in a git repository, run `sudo git -C /etc/nixos add kali.nix` first. Flakes cannot see files that git does not know.
6. **Reboot.** Group membership needs a new login, and envfs replaces `/bin`.
7. Run the check in §7.

**Decision: which GPU value?** Run `lspci | grep -E 'VGA|3D'`.

- **NVIDIA:** set up the driver first (rice guide §5.4 (not in this download)), then use `"nvidia"`.
- **AMD:** use `"amd"`. Older cards may not be supported; if hashcat finds no device, go back to `"cpu"`.
- **Intel, about 2020 or newer:** use `"intel"` *(generation cut-off: placeholder — unverified)*.
- **Virtual machine, or not sure:** keep `"cpu"`. Slow, but it always works.

### 6.2 Option B: try it in a virtual machine

You need Nix and a processor with virtualization turned on in the firmware. The virtual disk lands in the folder where you are, so go to the download first:

```bash
cd ~/nerv-nixos
nix --extra-experimental-features 'nix-command flakes' run path:$HOME/nerv-nixos/nixos-kali-workstation/config#vm
```

Log in as **kali**, password **kali**. The virtual disk is the file `~/nerv-nixos/kali-nix.qcow2`; delete it to start fresh.

> **Warning:** that password is public. Do not give this machine a network connection that others can reach.

### 6.3 Option C: a live USB stick

1. Build the image. Allow about **60 GB** free *(placeholder — unverified)*:
   ```bash
   cd ~/nerv-nixos
   nix --extra-experimental-features 'nix-command flakes' build path:$HOME/nerv-nixos/nixos-kali-workstation/config#iso
   ls ~/nerv-nixos/result/iso/
   ```
2. Write it to a stick, or copy it to a Ventoy stick (ventoy-usb-guide.md (not in this download)). **This erases the stick.** Read the device name twice with `lsblk`:
   ```bash
   sudo dd if=$(echo ~/nerv-nixos/result/iso/*.iso) of=/dev/sdX bs=4M status=progress oflag=sync
   ```
3. Boot it with Secure Boot off. Log in as **kali** / **kali**, and change the password with `passwd` before you join a network.

### 6.4 A real Kali beside it

For anything in §10, run Kali itself in a container. It shares your home folder and screen:

```bash
distrobox create --root --name kali --image docker.io/kalilinux/kali-rolling:latest
distrobox enter --root kali
```

Inside it, `apt` works as in any Kali. The image starts nearly empty, so install what you need:

```bash
sudo apt update
sudo apt install -y peass spiderfoot        # single tools, or:
sudo apt install -y kali-linux-headless     # the default set without a desktop
```

- `--root` lets scanners send raw packets. Leave it out for tools that do not need that; it is safer.
- To see a tool as a normal command on NixOS, run `distrobox-export --bin /usr/bin/<tool>` inside the container.
- The container uses NixOS's kernel. Wi-Fi drivers must be installed on NixOS, not in Kali.

## 7. Test it

Run [tools/test-system.sh](tools/test-system.sh) on the finished system **as your normal user**:

```bash
bash ~/nerv-nixos/nixos-kali-workstation/tools/test-system.sh
```

It touches only your own computer. To test Tor as well, which goes online, run `sudo systemctl start tor`, then the same line with ` --tor` at the end. It must end with **`All checks passed.`** Every failed line says what to look at. It checks results, not just that files exist: it records real packets, cracks a hash with a known answer, finds a port it opened itself, and confirms that a closed port is reported closed. That last check is the control. If it fails, nmap's other result means nothing.

If you installed only some groups, the checks for the missing ones fail and name what you left out. That is expected.

**Result on the test system (2026-12-26):** 17 of 17 passed for the user named in `kali.user`, with `--tor`. In an earlier pass, a second user who was *not* set up failed three: group, packet capture and Metasploit database. With Tor stopped, the Tor check fails. So those checks can fail when they should.

**Wi-Fi adapter**, if you have one. This is not in the script because it drops your connection:

```bash
sudo airmon-ng start wlan0            # use your interface name from `iw dev`
sudo aireplay-ng --test wlan0mon      # must print "Injection is working!"
sudo airmon-ng stop wlan0mon
sudo systemctl restart NetworkManager
```

The new interface may keep the name `wlan0`. "No such device" or a failed test means that the card or its driver cannot do it.

## 8. Safety and legal practice targets

**Warning: permission.** Get it in writing, with the exact systems and dates, before you scan anything that is not yours. An employer's, school's or neighbour's network is not yours.

**Warning: some tools affect everyone nearby.** `mdk4`, `aireplay-ng` deauthentication, `bettercap`, `responder` and `mitm6` disturb other people's devices on the same network or radio channel. Use them only on an isolated network that you own. Transmitting with `hackrf` needs a radio license in most bands.

**Warning: Tor hides less than people expect.** Here it covers only the programs that you start through it. Everything else, including DNS lookups by other programs, still shows your address. It carries only TCP connections: `ping`, UDP scans and nmap's `-sS` scans are blocked or go around it. It is not permission, and you should not scan through it: exit relays are run by volunteers. If you need the *whole* computer behind Tor, use Tails or Whonix, which are built for that.

**Warning: cloud tools can cost money and change things.** `pacu` attacks real accounts. Give `prowler` and `scoutsuite` a read-only key, and check your provider's testing rules first.

**Keep the workstation itself safe:**

- The firewall stays **on and closed**. Open a port only while you need it (§9).
- Do not work as root. The groups in Part 3 remove most reasons to.
- Members of the `wireshark` group can read all traffic on the machine. Add only yourself.
- Keep client data on an encrypted disk. Choose that when you install NixOS.
- Treat downloaded exploits as hostile. Read them, then run them in a virtual machine.

**A target that is yours.** OWASP Juice Shop is a web shop that is broken on purpose. This runs it so that only your computer can reach it:

```bash
podman run --rm -p 127.0.0.1:3000:3000 docker.io/bkimminich/juice-shop
```

Open `http://127.0.0.1:3000`, then try `nmap -sV -p 3000 127.0.0.1` and Burp Suite against it. Hosted labs such as Hack The Box, TryHackMe and PortSwigger's Web Security Academy give permission inside their own rules.

## 9. Everyday use, coming from Kali

- **Install a tool for good:** add its name to a list in `kali.nix`, then `sudo nixos-rebuild switch`. (Kali: `apt install`.)
- **Use a tool once:** `nix-shell -p sipvicious`. It is gone when you close the shell.
- **Remove a tool:** delete its name, then rebuild. (Kali: `apt remove`.)
- **Update everything:** `sudo nixos-rebuild switch --upgrade`. With a flake: `nix flake update`, then rebuild. (Kali: `apt full-upgrade`.)
- **Undo an update:** `sudo nixos-rebuild switch --rollback`, or pick an older entry in the boot menu.
- **Free disk space:** `sudo nix-collect-garbage --delete-older-than 30d`. This also deletes your undo points older than 30 days.
- **Catch a reverse shell:** `sudo nixos-firewall-tool open tcp 4444`, then `nc -lvnp 4444`. Close it with `sudo nixos-firewall-tool reset`.
- **Let `responder` or an SMB server listen:** open its ports the same way, for example `tcp 445`.
- **Go through a tunnel:** `ssh -D 1080 user@host`, then `proxychains4 nmap -sT ...`. Port **1080** is preset.
- **Send one program through Tor:** `sudo systemctl start tor`, wait about a minute, then `torsocks curl https://check.torproject.org/api/ip`. It must print `"IsTor":true`. `nyx` shows the connection. Stop it with `sudo systemctl stop tor`.
- **Browse through Tor:** run `tor-browser`. It brings its own Tor, so you do not need the line above.
- **Clean a file before you share it:** `mat2 photo.jpg` writes `photo.cleaned.jpg` without the hidden data. `mat2 --show photo.jpg` lists what is there.
- **Look for leaked keys:** `trufflehog filesystem ./project --no-verification`. Without that last option, it tries each key it finds against the real service.
- **Check a cloud account:** `aws configure`, then `prowler aws`. `scout aws` makes a report that opens in a browser.
- **Python packages:** `python3 -m venv venv && . venv/bin/activate`, then `pip install`. Or `pipx install <tool>`. A system-wide `pip install` does not work.
- **Run a downloaded binary:** `chmod +x tool && ./tool`. If it reports a missing `.so` file, add that library to `programs.nix-ld.libraries`.

**Commands with another name than in Kali or its tutorials** (checked on the built system):

- NetExec (the successor of CrackMapExec) is `nxc`.
- Impacket scripts have no prefix: `secretsdump.py`, not `impacket-secretsdump`.
- Volatility 3 is `vol`. testssl is `testssl.sh`. The PowerShell command is `pwsh`.
- ZAP is `zap`, not `zaproxy`. smbclient-ng is `smbclientng`.
- The AWS tool is `aws`, Azure's is `az`, ScoutSuite is `scout`, AFL++ is `afl-fuzz` and ROPgadget is `ROPgadget`.
- `yersinia` runs only as root: `sudo yersinia -G`.
- OnionShare is `onionshare` (window) and `onionshare-cli` (terminal).
- ligolo-ng is two commands: `ligolo-proxy` and `ligolo-agent`.
- The Social-Engineer Toolkit is `setoolkit`. BloodHound's collector is `bloodhound-python`; its web interface is not included.

**Files, not commands.** mimikatz and PowerSploit are in `/usr/share/windows-resources/`. The laudanum web shells are in `/usr/share/laudanum/`.

## 10. What Kali has that this does not

Kali's default install names **203** tools, not counting its own helper packages. The list is in [tools/kali-default.tsv](tools/kali-default.tsv), and `python tools/coverage.py` recounts it:

- **150 (74%)** are covered by `kali.nix`.
- **17** exist in NixOS but are left out as not security tools or rarely needed, such as Apache, PHP and MariaDB. Add them to a list if you want them.
- **36** are not packaged in NixOS 26.11. Use the container (§6.4).

**The missing ones people notice:** PEASS (`linpeas`, `winpeas`), PowerShell Empire with Starkiller, SpiderFoot, Legion, sslyze (use `testssl`), Patator (use `hydra` or `medusa`), skipfish, Fern (use `wifite2`), and the ready-made `webshells` and `windows-binaries` folders.

**Left out on purpose:** `dsniff`, because NixOS marks it insecure for a known memory bug, and `wapiti`, because it is marked broken in this release. `joomscan` exists but installs no command.

The name count is not a score. `kali.nix` also has tools that Kali does not install by default, such as feroxbuster, nuclei, Ghidra, bettercap and Volatility 3.

**Compared with Parrot.** The `cloud` and `privacy` groups follow Parrot 7.5, which has both and Kali's default install does not. Not covered: AnonSurf, which sends the whole computer through Tor (see §8 for why this file does not), and `sliver`, `autorecon` and `beef-xss`, which this release does not package. The Kali container has all three.

## 11. Troubleshooting

- **`Refusing to evaluate package ... unfree license`:** add the name it prints to `unfreeTools` in Part 1.
- **`undefined variable`:** a tool name is misspelled or does not exist in this release. The message gives the line.
- **`marked as broken` or `insecure`:** remove that tool and use the container. Do not switch the check off for the whole system.
- **`The option ... has conflicting definition values`:** your own configuration sets the same thing. For example, if you already set `users.users.<you>.shell`, use `kali.prompt = false;`.
- **`allowUnfreePredicate` and `allowUnfree`:** if your configuration has `nixpkgs.config.allowUnfree = true;`, all non-free software is allowed and the short list has no effect. Both can stay.
- **A warning that `pacu` or `awscli` will be removed:** harmless in 26.11. Pacu needs the old AWS tool, which NixOS drops in **27.05**. Delete `pacu` from `cloud` to stop the warning, or before you upgrade to 27.05.
- **`torsocks` says connection refused:** Tor is not running. `sudo systemctl start tor`, and wait a minute.
- **Wireshark shows no interfaces:** log out and in again, then run `id` and look for `wireshark`.
- **`db_status` says not connected:** open a **new** terminal, so that `MSF_DATABASE_CONFIG` is set, then check `systemctl status postgresql`. `sudo msfconsole` does not work with this database, because it logs in as you.
- **hashcat finds no device:** `hashcat -I` lists what it sees. Set `gpu = "cpu"` and rebuild.
- **The build fails after an update:** nothing changed on your system. Remove the tool that the error names, or wait a few days.

## 12. What it unlocks

- **A lab in one box.** Set `kali.virtualMachines = true;` and run Windows and Linux targets on a network with no way out.
- **A toolbox under version control.** Keep `/etc/nixos` in git, and you can say exactly which tool versions produced a report.
- **Auditing your own space.** The `wireless` and `hardware` groups hold tools for hidden-camera-audit-guide.md (not in this download).

## 13. Further reading

- Kali's metapackages and what is in them: `https://www.kali.org/tools/kali-meta/`
- Kali install sizes: `https://www.kali.org/docs/installation/installation-sizes/`
- NixOS options and packages search: `https://search.nixos.org`
- NixOS wiki, *Nix-ld*: `https://wiki.nixos.org/wiki/Nix-ld`
- Distrobox, supported containers: `https://distrobox.it/compatibility/`
- Wi-Fi adapters by chip: `https://github.com/morrownr/USB-WiFi`
- nix-security-box, more tool lists for NixOS: `https://github.com/fabaff/nix-security-box`
- What was checked and how: [verification-log.md](verification-log.md)
