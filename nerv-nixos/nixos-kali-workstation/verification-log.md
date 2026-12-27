# NixOS as a Kali-style workstation — verification log

> Working log for [README.md](README.md). Pass 1: **2026-12-26**. Pass 2, same day: groups `cloud` and `privacy` and ten more tools (§8). It records what was built, run, fetched and assumed, so that a later session can repeat any check.

## 1. Method

- **Package set:** `github:NixOS/nixpkgs/nixos-26.11` at commit `a70507a5bf7d2cf17e49402ec3da4471a4d2867d` (last modified 2026-12-23). `config/flake.lock` pins the same commit.
- **Build:** Nix 2.36.1 in the `nixos/nix` Docker image on x86_64. The full default configuration was built with `nix-build`, plus `boot.isContainer = true` and `networking.useDHCP = false`.
- **Boot:** the built system's `init` was started as process 1 in an empty privileged container, with systemd. The host had no KVM device, so no virtual machine was started.
- **Tests:** `tools/test-system.sh` ran inside it as a normal user.
- **Coverage:** Kali's list was read from its metapackage page into `tools/kali-default.tsv`. `python tools/coverage.py` counts it.

## 2. Results on the built system

- **Verified:** all 232 listed packages build or download. No failures. `systemctl is-system-running` printed `running`.
- **Verified:** size on disk **21.5 GiB** (`nix path-info -S`). An earlier draft of the list measured 8.1 GiB to download and 22.1 GiB unpacked (`nix-store --dry-run`); the download of the final list was not measured again, so the guide says "about 8 GiB".
- **Verified:** 13 of 13 checks passed for `kali.user`.
- **Verified (positive control):** the same script run by a user outside the setup failed the group, capture and database checks.
- **Verified:** 36 tools were started with a help or version option, and none reported a missing library or module. `nxc --version` returned exit code 1; `nxc smb 127.0.0.1` ran normally.
- **Verified:** with Docker's own `/etc/hosts` removed, the file is a normal file, a name added by hand resolves, and re-activation deletes that name.
- **Verified:** `nixos-firewall-tool open tcp 4444` adds the rule, and `reset` removes it.
- **Verified:** an unmodified Node.js 22.11.0 Linux binary runs through nix-ld.
- **Verified (evaluation only):** `desktop = "xfce"`, `virtualMachines = true`, `gpu` = intel, amd and nvidia, the `vm` app and the `iso` image all evaluate. A wrong group name gives a clear error that lists the valid names.

## 3. Faults found and corrected on the way

- **Failed:** `hydra` installed NixOS's build server, not the password tool. Found by the test script. Now `thc-hydra`. After that, the description of **every** listed package was read.
- **Failed:** the first capture check used `dumpcap -D`, which also passes for a user with no rights. It now records real packets.
- **Failed:** `mimikatz`, `powersploit` and `laudanum` install files but no command, so they were invisible. Now linked under `/usr/share`.
- **Failed:** `joomscan` installs no command. Removed.
- **Rejected by name:** `spike` (RISC-V simulator), `faraday` (Lightning Network tool), `hayabusa` (system-info tool), `havoc` (terminal emulator).
- **Rejected by status:** `dsniff` (marked insecure, CVE-2026-134753), `wapiti` (marked broken).

## 4. Live-fetched and read

- **Kali metapackages** — `https://www.kali.org/tools/kali-meta/`. Supports: contents of `kali-linux-default`, `kali-linux-headless`, `kali-tools-top10`.
- **Kali install sizes** — `https://www.kali.org/docs/installation/installation-sizes/`. Supports: 13G for `kali-linux-default` with Xfce, measured by Kali for 2024.1. Single source.
- **What is Kali Linux** — `https://www.kali.org/docs/introduction/what-is-kali-linux/`. Supports: Debian-based, penetration testing and auditing.
- **Kali container images** — `https://www.kali.org/docs/containers/official-kalilinux-docker-images/`. Supports: images come without the default tools; install `kali-linux-headless` with `apt`.
- **NixOS 26.11 announcement and release notes** — `https://nixos.org/blog/announcements/2026/nixos-2611/`, `https://nixos.org/manual/nixos/stable/release-notes`. Supports: 26.05 ends after 2026-12-31.
- **Distrobox compatibility** — `https://distrobox.it/compatibility/`. Supports: `docker.io/kalilinux/kali-rolling:latest` is a listed image.
- **NixOS wiki, Nix-ld** — `https://wiki.nixos.org/wiki/Nix-ld`. Supports: purpose and `programs.nix-ld.libraries`.
- **USB Wi-Fi adapter list** — `https://github.com/morrownr/USB-WiFi`, *Recommended Adapters for Kali Linux*. Supports: MT7612U and its adapters; RTL8812AU in the kernel from 6.14. Single source for monitor-mode quality.
- **Metasploit source, `lib/metasploit/framework/database.rb`** — `https://github.com/rapid7/metasploit-framework`. Supports: `MSF_DATABASE_CONFIG` names the database file. Confirmed by the running system.
- **NixOS module and package source** at the pinned commit. Supports: the Wireshark wrapper, envfs, firewall tool and wordlist behaviour.

## 5. Fetch attempted and failed

- **NixOS wiki, Wireshark** — `https://wiki.nixos.org/wiki/Wireshark` returned HTTP 404. The module source was read instead.

## 6. Search-confirmed only

- NixOS 26.11 ships Linux 7.3 — several release news titles agree.
- Xfce is Kali's default desktop — kali.org search summaries.

## 7. Open items

- **Open:** use the `cloud` tools on a real test account. Only starting them was checked.
- **Open:** when NixOS 27.05 appears, check `pacu`: it needs AWS CLI v1, which 27.05 removes.
- **Open:** boot the `vm` app and the live image on a computer with KVM; measure the image size (§3, §6.3).
- **Open:** memory and disk advice (§3) and free space for the image build (§6.3) are placeholders.
- **Open:** monitor mode, injection, Bluetooth, radio and GPU cracking on real hardware.
- **Open:** the Intel generation cut-off for the GPU setting (§6.1).
- **Open:** run the Kali container steps (§6.4) and the Juice Shop command (§8) on a finished system.
- **Open:** when NixOS 27.05 appears, change the version in `config/flake.nix`, rebuild, and run both scripts in `tools/` again.

## 8. Pass 2: `cloud`, `privacy` and ten more tools (2026-12-26)

Same package set and method as §1. The counts and sizes in §2 are those of pass 1.

- **Verified:** 256 packages in 14 groups build. Size on disk **26.3 GiB**. A dry run before the build gave 7.7 GiB to download. `systemctl is-system-running` printed `running`.
- **Verified:** the descriptions of all 24 new packages were read; each is the intended tool. All were started once without a missing library or module.
- **Verified:** 16 of 16 offline checks passed, and 17 of 17 with `--tor`.
- **Verified:** Tor is off after boot, listens on 127.0.0.1:9050 only, and its control socket answers `kali.user`. Tor's check page said `true` through `torsocks` and `false` without it.
- **Verified (negative control):** with Tor stopped, `torsocks` refuses to connect instead of going around Tor, and the Tor check fails.
- **Verified:** `onionshare-cli --local-only` serves a file, and `prowler aws --list-services` lists 91 services.
- **Verified (evaluation only):** Xfce, `privacy` alone, and `top10` with `recon` evaluate; a wrong group name is rejected.

**Faults found and corrected**

- **Failed:** `mat2` 0.15.0 does not build at the pinned commit: two of its own tests fail, because a newer exiftool reports a harmless `Orientation` value for JPEG XL. The fix is merged in NixOS (`release-26.11`, pull request 605339) but was not in the channel. `kali.nix` applies the same patch. Tested against both recipes: it is added once to the old one and not added again to the fixed one.
- **Failed:** the TruffleHog check passed `--no-update`, which the NixOS package already adds. The test was wrong, not the tool.
- **Failed once:** the Tor check, in 1 of 22 online attempts, with no answer recorded. Treated as a network fault; the check now tries three times and prints both answers.

**Parrot and Kali compared** — package indexes read from `https://deb.parrot.sh/parrot/dists/echo/` and `https://http.kali.org/kali/dists/kali-rolling/` (main, contrib, non-free; amd64). Supports: Parrot 7.5 has cloud and privacy groups; `anonsurf` is not in Kali; `sliver`, `autorecon` and `beef-xss` are in Kali. None of the three is in NixOS 26.11 under those names.

## 9. Pass 3, 2026-12-27: beside the NERV desktop

- **Verified:** with the group `top10` and `desktop = "none"`, `kali.nix` was built and started in a **virtual machine** beside the [NERV desktop](../nerv-hyprland/README.md). 11 of 16 checks passed; the other five need groups that were left out.
- **Failed, then fixed:** the first terminal of a new user showed the Z Shell setup questions. `shellInit` in Part 3 now turns them off.
- **Changed:** the hint of the `hashcat` check now names the `passwords` group first.
