# nerv-essentials.nix beside the desktop: every program starts, the services work, and nothing goes to the internet by itself.
wrong = []
def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + f": {str(seen)[:300]}")
    if not good: wrong.append(what)
def run(cmd):
    code, out = machine.execute(f"su - alice -c {shlex.quote(cmd)} 2>&1", timeout=60); return code, out.strip()

machine.wait_for_unit("multi-user.target")
for name in ("micro -version", "gh --version", "python3 --version", "shellcheck --version", "claude --version", "codex --version", "bwrap --version", "gemini --version", "nmap --version", "mitmproxy --version", "gitleaks version", "semgrep --version", "osv-scanner --version", "trivy --version",
             "restic version", "keepassxc-cli --version", "vulnix --version", "lynis show version", "git --version", "direnv --version", "tshark --version", "virt-manager --version", "podman --version", "fwupdmgr --version"):
    code, out = run(name); check(name.split()[0], code == 0, out[:90].replace("\n", " "))
check("control: a program that is not there fails", run("no-such-program --version")[0] != 0)
check("every program in the list of the file is named here", machine.succeed("cat /etc/essentials-count").strip() == "19", "19 in the list, 6 by options")
code, out = run("command -v wireshark virt-manager keepassxc zenmap git"); check("the programs with a window are there", code == 0, out.split())
code, out = run("echo $EDITOR"); check("micro is the editor", out == "micro", out)
code, out = run("id -nG"); check("your user is in the two groups, and keeps the others", {"wireshark", "libvirtd", "video"} <= set(out.split()), out)
code, out = run("dumpcap -i lo -a duration:3 -w /tmp/net.pcapng & sleep 1; ping -c 2 127.0.0.1 >/dev/null; wait; tshark -r /tmp/net.pcapng | grep -c ICMP"); check("network traffic can be captured without a password", out.splitlines()[-1] == "4", out[-80:])
code, out = run("virsh -c qemu:///system list --all"); check("virtual machines can be managed without a password", code == 0 and "Id" in out, out)
machine.succeed("useradd -m -G users guest"); codes = [machine.execute(f"su - guest -c {shlex.quote(c)} 2>&1")[0] for c in ("true", "timeout 10 virsh -c qemu:///system list", "timeout 5 dumpcap -i lo -a duration:1 -w /tmp/g")]; check("control: a user without the groups may do neither", codes[0] == 0 and codes[1] != 0 and codes[2] != 0, codes)
code, out = run("podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null"); check("podman works without administrator rights", out == "true", out)
code, out = run("export RESTIC_PASSWORD=x; mkdir -p a; echo hello > a/f; restic -q init -r r && restic -q -r r backup a && restic -q -r r restore latest --target b >/dev/null && find b -name f -exec cat {} +"); check("restic makes a backup and brings it back", out.endswith("hello"), out[-100:])
machine.succeed("busctl introspect org.freedesktop.fwupd / >/dev/null"); check("the firmware service answers", True)
timers = machine.succeed("systemctl list-timers --all --no-legend"); check("no timer goes to the internet for firmware", "fwupd" not in timers, timers)
code, out = run("env | grep -E '^(GH_|TRIVY_|SEMGREP_)' | sort"); check("the reports of gh, trivy and semgrep are off", {"GH_TELEMETRY=false", "GH_NO_UPDATE_NOTIFIER=1", "TRIVY_DISABLE_TELEMETRY=true", "TRIVY_SKIP_VERSION_CHECK=true", "SEMGREP_SEND_METRICS=off", "SEMGREP_ENABLE_VERSION_CHECK=0"} <= set(out.split()), out.split()); check("codex does not look for new versions", "check_for_update_on_startup = false" in machine.succeed("cat /etc/codex/config.toml"))
check("no service failed", "0 loaded" in (s := machine.succeed("systemctl --failed")), s)
settings = json.loads(machine.succeed("cat /etc/gemini-cli/settings.json")); check("gemini sends no reports and does not update itself", not settings["privacy"]["usageStatisticsEnabled"] and not settings["general"]["enableAutoUpdate"], settings)
print("WRONG:", wrong if wrong else "nothing"); assert not wrong, wrong
