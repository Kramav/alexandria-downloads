#!/usr/bin/env bash
# Checks a system built with kali.nix. Run as your normal user, not root:
#     bash test-system.sh
# It touches only this computer (127.0.0.1). Takes about a minute.
# With --tor it also goes online, to test Tor. Start Tor first:
#     sudo systemctl start tor && bash test-system.sh --tor
# Prints PASS or FAIL per check; exit code 1 if anything failed.

fails=0
tmp=$(mktemp -d)
trap 'kill $web 2>/dev/null; rm -rf "$tmp"' EXIT

check() { # check "name" "hint if it fails" command...
  local name=$1 hint=$2; shift 2
  if "$@" >"$tmp/out" 2>&1; then echo "PASS  $name"
  else echo "FAIL  $name"; echo "      -> $hint"; tail -n 3 "$tmp/out" | sed 's/^/      | /'; fails=$((fails + 1)); fi
}

[ "$(id -u)" -ne 0 ] || { echo "Run this as your normal user, not root."; exit 1; }

tools_present() {
  local t bad=0
  for t in nmap sqlmap nxc aircrack-ng burpsuite msfconsole theHarvester ffuf \
           feroxbuster hydra john hashcat certipy evil-winrm secretsdump.py \
           searchsploit chisel bettercap wireshark wifite ghidra r2 vol yara \
           proxmark3 proxychains4 legba ldeep azurehound p0f yersinia afl-fuzz \
           pwninit ROPgadget dcfldd regripper aws az pacu peirates prowler \
           s3scanner scout trivy trufflehog mat2 nyx onionshare onionshare-cli \
           tor-browser torsocks; do
    command -v "$t" >/dev/null || { echo "missing command: $t"; bad=1; }
  done
  return $bad
}
in_group()   { id -nG | tr ' ' '\n' | grep -qx wireshark || { id -nG; return 1; }; }
capture()    { # record this script's own web request on the loopback interface
  dumpcap -q -i lo -f 'tcp port 8099' -a duration:4 -w "$tmp/cap.pcapng" & local pid=$!
  sleep 2; python3 -c 'import urllib.request as u; u.urlopen("http://127.0.0.1:8099")'
  wait $pid || return 1
  [ "$(tshark -r "$tmp/cap.pcapng" 2>/dev/null | wc -l)" -gt 0 ]
}
scan_open()  { nmap -Pn -sT -p 8099 127.0.0.1 | grep -q '8099/tcp open'; }
scan_shut()  { ! nmap -Pn -sT -p 8098 127.0.0.1 | grep -q '8098/tcp open'; }
crack() { # md5 of "kali"
  printf 'kali' | md5sum | cut -d' ' -f1 >"$tmp/hash"
  hashcat -m 0 -a 3 --potfile-disable --session "t$$" -o "$tmp/found" "$tmp/hash" '?l?l?l?l' || return 1
  grep -q ':kali$' "$tmp/found"
}
msf_db()     { msfconsole -q -x 'db_status; exit' | tee "$tmp/msf" | grep -q 'Connected to'; }
payloads()   { [ -s /usr/share/windows-resources/mimikatz/x64/mimikatz.exe ] && [ -s /usr/share/laudanum/php/shell.php ]; }
words()      { [ "$(wc -l </usr/share/wordlists/rockyou.txt)" -gt 14000000 ]; }
shebang()    { printf '#!/bin/bash\necho ok\n' >"$tmp/s.sh"; chmod +x "$tmp/s.sh"; [ "$("$tmp/s.sh")" = ok ]; }
pylibs()     { PWNLIB_NOTERM=1 python3 -c 'import scapy.all, pwn, requests, bs4, Crypto'; }
hosts()      { [ -f /etc/hosts ] && [ ! -L /etc/hosts ]; }
secrets()    { # a leaked key must be found, and a clean folder must stay clean
  mkdir -p "$tmp/leak" "$tmp/clean"; echo hello >"$tmp/clean/a.txt"
  ssh-keygen -q -t rsa -b 2048 -m PEM -N '' -f "$tmp/leak/key" || return 1
  trufflehog filesystem "$tmp/leak" --no-verification --json 2>/dev/null | grep -q DetectorName || return 1
  ! trufflehog filesystem "$tmp/clean" --no-verification --json 2>/dev/null | grep -q DetectorName
}
metadata()   { # put an author in a picture, clean it, look again
  python3 - "$tmp/p.png" <<'E2' || return 1
import struct, sys, zlib
def c(k, d): return struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + c(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0))
    + c(b"tEXt", b"Author\0kali-test") + c(b"IDAT", zlib.compress(b"\0\0\0\0")) + c(b"IEND", b""))
E2
  grep -q kali-test "$tmp/p.png" && mat2 "$tmp/p.png" || return 1
  [ -s "$tmp/p.cleaned.png" ] && ! grep -q kali-test "$tmp/p.cleaned.png"
}
tor_idle()   { ! systemctl is-enabled --quiet tor || { systemctl is-enabled tor; return 1; }; }
tor_works()  { # Tor's own page must say yes through Tor, and no without it
  local url=https://check.torproject.org/api/ip try via direct
  for try in 1 2 3; do   # one lost connection is normal on Tor
    via=$(torsocks curl -s -m 30 $url); direct=$(curl -s -m 15 $url)
    [[ $via == *'"IsTor":true'* && $direct == *'"IsTor":false'* ]] && return 0
  done
  echo "through Tor: ${via:-no answer}"; echo "without Tor: ${direct:-no answer}"; return 1
}
firewall()   { systemctl is-active --quiet firewall; }

python3 -m http.server 8099 --bind 127.0.0.1 >/dev/null 2>&1 & web=$!
sleep 1

check "tools from every group are installed" "a group is missing from kali.toolsets (fine if you removed it)" tools_present
check "you are in the wireshark group"       "log out and back in; check kali.user" in_group
check "packet capture works without root"    "same cause as the line above" capture
check "nmap finds an open port"              "nmap is broken" scan_open
check "nmap reports a closed port as closed" "control: if this fails, do not trust the line above" scan_shut
check "hashcat cracks a known hash"          "needs the passwords group; or kali.gpu does not match your hardware, try cpu" crack
check "metasploit reaches its database"      "systemctl status postgresql" msf_db
check "rockyou wordlist is in place"         "ls -l /usr/share/wordlists" words
check "mimikatz and web shells are in place" "needs the windows and web groups" payloads
check "scripts with #!/bin/bash run"         "envfs is not mounted; reboot once" shebang
check "python can import exploit libraries"  "see pythonLibraries in kali.nix" pylibs
check "/etc/hosts is an editable file"       "environment.etc.hosts.mode is missing" hosts
check "firewall is running"                  "systemctl status firewall" firewall
check "trufflehog finds a planted key"       "needs the cloud group" secrets
check "mat2 removes hidden data from a file" "needs the privacy group" metadata
check "tor does not start by itself"         "something else enables services.tor at boot" tor_idle
[ "$1" = --tor ] && check "tor hides the address of a program" "sudo systemctl start tor; wait a minute; try again" tor_works

echo; [ $fails -eq 0 ] && echo "All checks passed." || { echo "$fails check(s) failed."; exit 1; }
