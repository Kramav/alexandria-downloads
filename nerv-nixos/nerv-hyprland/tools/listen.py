# Listen with real keys: listening without a password, finding a command, a lesson, and nothing left behind.
wrong = []
def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + f": {str(seen)[:1500]}")
    if not good: wrong.append(what)
def ask(part, call="state"): return machine.succeed(user(f"quickshell ipc -p /etc/nerv/shell/wall.qml call {part.replace('listen', 'wire')} {call}")).strip()
def wait(part, test, timeout=25):
    end = time.time() + timeout
    while True:
        s = json.loads(ask(part))
        if test(s) or time.time() > end: return s
        time.sleep(0.3)
def write(text): machine.send_chars(text, delay=0.03); machine.sleep(0.6)
def record(): return machine.execute("ls -R /run/user/1000/nerv-listen 2>/dev/null | grep -c pcapng")[1].strip()
start_all()
machine.succeed("mkdir -p /srv/a && echo '<h1>hello</h1>' > /srv/a/index.html && chmod -R a+rX /srv")
sign_in()
machine.succeed(user("systemd-run --user -u web1 python3 -m http.server 8080 -d /srv/a >/dev/null 2>&1"))

# ---- Listen ----
machine.send_key("meta_l-shift-w"); s = wait("listen", lambda s: s["open"] and s["ready"]); machine.sleep(1)
check("Listen opens and does not listen", not s["live"] and machine.succeed("pgrep -fc [d]umpcap || true").strip() == "0", s["places"]); machine.screenshot("listen-ask")
for _ in range(4):
    if s["place"] == "lo": break
    machine.send_key("tab"); machine.sleep(0.4); s = json.loads(ask("listen"))
machine.send_key("ret"); s = wait("listen", lambda s: s["live"]); machine.sleep(3); check("the listener runs", machine.succeed("pgrep -fc [d]umpcap || true").strip() != "0", (json.loads(ask("listen")) | {"counts": 0}, machine.execute("ps ax -o comm,args | grep -i 'shark\\|dumpcap' | cut -c1-200")[1]))
machine.succeed(user("curl -s http://127.0.0.1:8080/ >/dev/null")); s = wait("listen", lambda s: s["packets"] > 5)
check("it listens without a password", s["live"] and s["packets"] > 5, (s["note"], s["packets"], s["partners"][:2])); machine.sleep(1.5); machine.screenshot("listen-who")
machine.send_key("slash"); machine.sleep(1.5); write("website"); s = wait("listen", lambda s: s["counts"].get("http")); machine.sleep(0.5); machine.screenshot("listen-find")
check("a plain word finds the command, with its number", "http" in s["view"]["found"] and s["counts"]["http"] >= 2, (s["view"], s["counts"].get("http")))
machine.send_key("ctrl-a"); write("without a lock"); machine.send_key("ret"); s = wait("listen", lambda s: s["page"] == "list" and s["total"]); check("Enter shows these packets while it listens", s["filter"] == "http" and s["total"] >= 2, (s["filter"], s["total"], s["bad"]))
s = wait("listen", lambda s: s["layers"] >= 4); machine.screenshot("listen-list")
machine.send_key("f"); s = wait("listen", lambda s: s["text"] > 3); machine.sleep(1); check("F puts the talk together", s["page"] == "text" and s["text"] > 3, s["text"])
machine.send_key("w"); end = time.time() + 40
while "org.wireshark" not in machine.succeed(user("hyprctl clients -j")).lower() and time.time() < end: time.sleep(1)
seen = machine.succeed(user("hyprctl clients -j")).lower()
check("W opens the real Wireshark with the record", "org.wireshark" in seen, (json.loads(ask("listen"))["note"], machine.execute("ps ax -o args | grep -i '[w]ireshark' | cut -c1-200; journalctl -b -o cat | grep -i wireshark | tail -5")[1])); machine.sleep(4); machine.screenshot("listen-shark")
machine.succeed(user("pkill -i wireshark || true")); machine.sleep(2)
check("the record exists while the window is open", record() != "0", record())
ask("listen", "learn 6"); s = wait("listen", lambda s: s["page"] == "learn"); machine.sleep(1.5)
write("tcp.flags.syn == 1"); machine.send_key("ret"); s = wait("listen", lambda s: s["answer"]); check("an answer that is close is not right", s["answer"] and not s["answer"]["good"] and s["learned"] == [], s["answer"])
write(" && tcp.flags.ack == 0"); machine.send_key("ret"); s = wait("listen", lambda s: s["learned"]); check("the right answer counts and is kept", s["learned"] == [5], s["answer"]); machine.sleep(1); machine.screenshot("listen-lesson")
machine.send_key("meta_l-shift-w"); machine.sleep(3); s = json.loads(ask("listen"))
check("closed: nobody listens and the record is gone", not s["open"] and machine.succeed("pgrep -fc [d]umpcap || true").strip() == "0" and record() == "0", (s["open"], record()))
bad = machine.execute("journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-wall.service | grep -aE '(parts/(scan|listen)|kit/).*(Error|Unable|undefined|Cannot)' | sort | uniq -c | head -5")[1]; check("no complaint of the program", bad == "", bad)
assert not wrong, wrong
