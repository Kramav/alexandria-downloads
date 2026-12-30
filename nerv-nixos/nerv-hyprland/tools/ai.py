# The AI window with pretend providers: no provider, writing, the question band by real keys, restart of the wall, choice of model.
wrong = []
def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + f": {str(seen)[:400]}")
    if not good: wrong.append(what)
def win(): return json.loads(machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call ai state")))
def wait(test, timeout=20):
    end = time.time() + timeout
    while True:
        s = win()
        if test(s) or time.time() > end: return s
        time.sleep(0.3)
def there(path): return machine.execute(f"test -e {path}")[0] == 0
def notes(): return machine.succeed("cat /home/alice/work/notes.txt")
def write(text): machine.send_chars(text + "\n")
def asks(s): return s["ask"] and s["view"] and s["view"]["ready"]
start_all(); sign_in(); open_store()
check("closed, no helper runs", machine.execute("pgrep -f '[n]erv-ai.py'")[0] != 0)
machine.send_key("meta_l-c"); s = wait(lambda s: s["known"]); machine.sleep(1); check("without a provider it says so, and nothing is sent", s["open"] and s["partners"] == [], s); machine.screenshot("ai-none")
machine.send_key("esc"); s = wait(lambda s: not s["open"]); check("Esc closes it", not s["open"])
machine.succeed(user("systemd-run --user --unit=providers pretend-ai"))
book = {"partners": [{"name": "Chat", "kind": "chat", "base": "http://127.0.0.1:9001/v1", "model": "vendor/large"}, {"name": "Claude", "kind": "anthropic", "base": "http://127.0.0.1:9002", "model": "claude-opus-5-6"}]}
machine.succeed(user(f"mkdir -p ~/.config/nerv ~/work && printf %s {shlex.quote(json.dumps(book))} > ~/.config/nerv/ai.json; printf 'line one\\nyellow = 80\\nline three\\n' > ~/work/notes.txt"))
for name, key in (("Chat", "k-chat"), ("Claude", "k-ant")): machine.succeed(user(f"printf {key} | timeout 60 secret-tool store --label test service nerv-ai partner {name}"))
machine.sleep(32); check("the helper ends by itself", machine.execute("pgrep -f '[n]erv-ai.py'")[0] != 0)
machine.succeed(user("cd ~/work && nerv-ai here")); s = wait(lambda s: s["folder"].endswith("/work")); machine.sleep(1); check("nerv-ai here opens a talk in this folder", s["open"] and s["folder"] == "~/work" and s["partner"] == "Chat", [s["folder"], s["partner"]]); machine.screenshot("ai-empty")
write("fix it"); s = wait(lambda s: s["ask"]); machine.send_key("ret"); early = win(); s = wait(asks)
check("the first page makes room for the talk", not s["view"]["empty"], s["view"]); check("a key that comes too early does not answer", "80" in notes() and early["ask"] and s["ask"]["what"] == "change", s["ask"]); machine.screenshot("ai-ask")
machine.send_key("ret"); s = wait(lambda s: asks(s) and s["ask"]["what"] == "run"); check("Enter allows the change once, and the command asks again", "yellow = 75" in notes() and s["ask"]["what"] == "run", s["ask"]); machine.screenshot("ai-run")
machine.send_key("ret"); s = wait(lambda s: s["state"] == "idle" and not s["ask"]); machine.sleep(1); check("the answer is complete", s["items"][-1]["text"].endswith("under load.") and s["facts"]["commands"] == 1 and s["facts"]["more"] == 1, s["facts"]); machine.screenshot("ai-done")
write("evil"); wait(asks); machine.send_key("tab"); machine.sleep(1); write("keep my notes"); s = wait(lambda s: s["state"] == "idle" and not s["ask"])
check("Tab says why, and a No stops the command", "yellow = 75" in notes() and not there("/home/alice/work/evil") and "keep my notes" in machine.succeed("tail -n 1 /tmp/ai-said"), s["items"][-1])
write("long"); s = wait(asks); machine.send_key("ret"); machine.sleep(1); a = win(); machine.screenshot("ai-long"); check("a long command needs its end on the screen before Enter counts", a["ask"] and not a["view"]["whole"], a["view"])
for _ in range(25): machine.send_key("down")
s = wait(lambda s: s["view"]["whole"]); check("the down key shows the end", s["view"]["whole"], s["view"]); machine.send_key("esc"); s = wait(lambda s: s["state"] == "idle"); check("Esc refuses", "refused the long one" in s["items"][-1]["text"], s["items"][-1])
write("slow"); wait(asks); machine.send_key("ret"); wait(lambda s: s["state"] == "works" and not s["ask"]); machine.sleep(1)
machine.succeed(user("systemctl --user restart nerv-wall")); machine.sleep(3); alive = machine.execute("pgrep -f '[s]leep 97'")[0] == 0; machine.wait_until_succeeds(user("quickshell ipc -p /etc/nerv/shell/wall.qml call ai state"), timeout=60); machine.sleep(4)
machine.send_key("meta_l-c"); s = wait(lambda s: s["known"] and s["items"] and s["view"]); check("the work goes on while the wall restarts, and the talk comes back", alive and s["state"] == "works" and s["title"].startswith("fix it"), [alive, s["state"], s["title"]])
machine.sleep(1); machine.send_key("esc"); s = wait(lambda s: s["state"] == "idle"); check("Esc stops the work and all that it started", s["state"] == "idle" and s["open"] and machine.execute("pgrep -f '[s]leep 97'")[0] != 0, s["state"])
machine.send_key("ctrl-m"); s = wait(lambda s: s["models"] == 4 and s["view"]["mode"] == "model"); machine.sleep(1); machine.screenshot("ai-model"); check("the models of all providers are in one list", s["models"] == 4, s["view"])
machine.send_chars("opus"); machine.sleep(1); machine.send_key("ret"); s = wait(lambda s: s["partner"] == "Claude"); check("typing finds a model, and the talk goes on with it", s["partner"] == "Claude" and s["model"] == "claude-opus-5-6", [s["partner"], s["model"]])
write("hello"); s = wait(lambda s: s["state"] == "idle" and s["items"][-1]["kind"] == "say" and "several parts" in s["items"][-1]["text"]); check("the other provider answers", "several parts" in s["items"][-1]["text"], s["items"][-1])
old = s["talk"]; machine.send_key("ctrl-n"); s = wait(lambda s: s["talk"] != old); machine.send_key("ctrl-1"); t = wait(lambda s: s["talk"] == old); check("Ctrl+N begins a talk, Ctrl+1 goes back", s["talk"] != old and t["talk"] == old, [s["talk"], t["talk"]])
found = machine.execute("grep -rlaE -D skip 'k-cha[t]|k-an[t]' /home/alice /etc/nerv/ /run/user/1000 2>/dev/null")[1].split(); check("a key stands in no file", found == [], found)
modes = machine.succeed("find /home/alice/.local/state/nerv/ai -type f ! -perm 600"); check("talks are readable only for you", modes == "", modes)
bad = machine.execute("journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-wall.service | grep -aE 'parts/ai|Traceback' | sort | uniq -c | head -5; journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-ai.service | grep -a Traceback")[1]; check("no complaint of the programs", bad == "", bad)
assert not wrong, wrong
