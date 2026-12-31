# Scan with real keys: a scan of this machine, the question for the password, and Esc that stops everything.
wrong = []
def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + f": {str(seen)[:300]}")
    if not good: wrong.append(what)
def ask(part, call="state"): return machine.succeed(user(f"quickshell ipc -p /etc/nerv/shell/wall.qml call {part} {call}")).strip()
def wait(part, test, timeout=25):
    end = time.time() + timeout
    while True:
        s = json.loads(ask(part))
        if test(s) or time.time() > end: return s
        time.sleep(0.3)
def asked():
    end = time.time() + 15
    while machine.execute("pgrep -f '[r]un0.*nmap'")[0]:
        assert time.time() < end, ("nobody asked for the password", ask("scan"), machine.execute("journalctl -b -o cat | grep -aiE 'run0|polkit' | tail -5")[1])
        time.sleep(0.3)
    while not wall_state().get("permit"):          # the window for the password stands on the screen
        assert time.time() < end + 10, "no window for the password"
        time.sleep(0.3)
def write(text): machine.send_chars(text, delay=0.03); machine.sleep(0.6)
start_all()
machine.succeed("mkdir -p /srv/a && echo '<h1>hello</h1>' > /srv/a/index.html && chmod -R a+rX /srv")
sign_in()
machine.succeed(user("systemd-run --user -u web1 python3 -m http.server 8080 -d /srv/a >/dev/null 2>&1")); machine.succeed("systemd-run -u web2 python3 -m http.server 23 -d /srv/a >/dev/null 2>&1")

# ---- Scan ----
before = machine.succeed("pgrep -c nmap || true").strip()
machine.send_key("meta_l-shift-m"); s = wait("scan", lambda s: s["open"]); machine.sleep(2)
check("Scan opens and nothing runs", s["page"] == "aim" and before == "0" and machine.succeed("pgrep -c nmap || true").strip() == "0", s); machine.screenshot("scan-aim")
machine.send_key("ctrl-a"); write("-iL /etc/passwd"); machine.send_key("ret"); machine.sleep(1); s = json.loads(ask("scan")); check("an option instead of an address is refused", s["page"] == "aim" and s["plan"]["bad"], s["plan"])
machine.send_key("ctrl-a"); write("127.0.0.1"); machine.sleep(0.5); machine.send_key("ret")
s = wait("scan", lambda s: s["state"] in ("done", "no")); doors = {p["n"]: p for h in s["hosts"] for p in h["ports"]}
check("a quick look finds both doors", {23, 8080} <= set(doors) and doors[23]["risk"] and not doors[8080]["risk"], (s["state"], s["note"], list(doors))); machine.sleep(1); machine.screenshot("scan-map")
machine.succeed("systemctl stop web2")
machine.send_key("n"); machine.sleep(0.6); machine.send_key("down"); machine.send_key("down"); machine.sleep(0.6); machine.send_key("ret")
asked(); machine.sleep(2); machine.screenshot("scan-password")
check("without the password, no nmap runs", machine.succeed("pgrep -xc nmap || true").strip() == "0")
write(SECRET); machine.send_key("ret"); s = wait("scan", lambda s: s["state"] in ("done", "no"), 100)
host = next((h for h in s["hosts"] if h["ip"] == "127.0.0.1"), {"ports": [], "gone": []}); web = next((p for p in host["ports"] if p["n"] == 8080), {})
check("Everything works with the password and names the program", s["state"] == "done" and "SimpleHTTP" in web.get("program", ""), (s["state"], s["note"], web))
check("it knows which door is closed since last time", host["gone"] == [23] and not web.get("new"), host["gone"])
rights = machine.succeed("stat -c '%a %U' /home/alice/.local/state/nerv/scan /home/alice/.local/state/nerv/scan/*.json | sort -u").split("\n")[:-1]; check("the results are readable only for you", rights == ["600 alice", "700 alice"], rights)
machine.send_key("n"); machine.sleep(0.5); machine.send_key("ret"); asked(); machine.sleep(2); write(SECRET); machine.send_key("ret"); machine.wait_until_succeeds("pgrep -x nmap", timeout=20)
machine.sleep(2); machine.send_key("esc"); machine.sleep(4); check("Esc stops nmap, also with administrator rights", machine.succeed("pgrep -xc nmap || true").strip() == "0")
ask("scan", "close")

bad = machine.execute("journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-wall.service | grep -aE '(parts/(scan|listen)|kit/).*(Error|Unable|undefined|Cannot)' | sort | uniq -c | head -5")[1]; check("no complaint of the program", bad == "", bad)
assert not wrong, wrong
