"""The helper of the AI window alone, against pretend providers. No virtual machine: about a minute.
ai-bench.py PYTHON NERV-AI.PY PRETEND-AI.PY [claude]    with "claude" it also drives the real program Claude Code against the pretend server."""
import json, os, shutil, socket, subprocess, sys, tempfile, time
py, tool, server = sys.argv[1:4]; T = tempfile.mkdtemp(); os.chdir(T); wrong = []
for d in ("bin", "run", "home/work", "state", "config/nerv"): os.makedirs(d)
W = os.path.realpath("home/work"); LOG = T + "/said"
open("home/outside.txt", "w").write("outside\n")
def fresh():
    open(W + "/notes.txt", "w").write("line one\nyellow = 80\nline three\n"); open(W + "/.env", "w").write("KEY=1\n")
    if not os.path.islink(W + "/way-out"): os.symlink("../outside.txt", W + "/way-out")
def sh(name, text): open("bin/" + name, "w").write("#!/bin/sh\n" + text); os.chmod("bin/" + name, 0o755)
sh("secret-tool", 'case "$5" in Chat|Strict) printf k-chat;; Wrong) printf nope;; Claude) printf k-ant;; esac'); sh("notify-send", f'echo "$@" >> {T}/notes')
P = [{"name": "Chat", "kind": "chat", "base": "http://127.0.0.1:9001/v1", "model": "vendor/large"}, {"name": "Strict", "kind": "chat", "base": "http://127.0.0.1:9001/strict/v1", "model": "old"}, {"name": "Wrong", "kind": "chat", "base": "http://127.0.0.1:9001/v1", "model": "x"},
     {"name": "Claude", "kind": "anthropic", "base": "http://127.0.0.1:9002", "model": "claude-opus-5-6"}, {"name": "Code", "kind": "claude-code", "free": True, "model": "default"}, {"name": "Spare", "kind": "anthropic", "base": "http://127.0.0.1:9002", "model": "claude-opus-5-6"}, {"name": "Open", "kind": "chat", "base": "http://ai.example.com/v1", "model": "x"}]
json.dump({"partners": P}, open("config/nerv/ai.json", "w"))
env = {**os.environ, "PATH": f"{T}/bin:" + os.environ["PATH"], "HOME": T + "/home", "XDG_RUNTIME_DIR": T + "/run", "XDG_STATE_HOME": T + "/state", "XDG_CONFIG_HOME": T + "/config", "ANTHROPIC_BASE_URL": "http://127.0.0.1:9002", "ANTHROPIC_API_KEY": "k-spare", "CLAUDE_CODE_OAUTH_TOKEN": "k-plan", "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1", "DISABLE_AUTOUPDATER": "1"}
prov = subprocess.Popen([py, server, LOG]); desk = subprocess.Popen([py, tool, "serve"], env=env)
class Win:
    def __init__(s):
        for _ in range(100):
            try: s.s = socket.socket(socket.AF_UNIX); s.s.connect(T + "/run/nerv-ai/door"); break
            except OSError: time.sleep(0.1)
        s.f = s.s.makefile("rb"); s.items = []; s.ask = None; s.talk = ""; s.talks = {}; s.facts = {}; s.notes = []; s.models = {}; s.full = {}
    def tell(s, **d): s.s.sendall((json.dumps(d) + "\n").encode())
    def until(s, test, limit=25):
        end = time.time() + limit
        while not test():
            s.s.settimeout(max(0.1, end - time.time()))
            try: line = s.f.readline()
            except TimeoutError: s.f = s.s.makefile("rb"); return False
            d = json.loads(line); t = d["t"]
            if t == "talk": s.talk, s.items, s.ask, s.full = d["talk"], d["items"], d["ask"], d
            elif t == "talks": s.talks = {r["id"]: r["state"] for r in d["rows"]}
            elif t == "note": s.notes.append(d["text"])
            elif t == "models": s.models[d["partner"]] = d
            elif d.get("talk") != s.talk: pass
            elif t == "item":
                if d["item"]["n"] < len(s.items): s.items[d["item"]["n"]] = d["item"]
                else: s.items.append(d["item"])
            elif t == "grow": s.items[d["n"]]["text"] += d["text"]
            elif t == "ask": s.ask = d["ask"]
            elif t == "facts": s.facts = d["facts"]
        return True
    def idle(s, limit=25): return s.until(lambda: s.talks.get(s.talk) == "idle", limit)
    def wait(s, limit=25): return s.until(lambda: s.ask or s.talks.get(s.talk) == "idle", limit)
    def new(s, partner, model="m"): old = s.talk; s.tell(do="new", folder=W); s.until(lambda: s.talk != old); s.tell(do="model", partner=partner, model=model); s.until(lambda: s.full["partner"] == partner)
    def say(s, text): s.until(lambda: s.talks.get(s.talk) == "idle"); n = len(s.items); s.tell(do="say", text=text); s.until(lambda: len(s.items) > n and s.talks.get(s.talk) != "idle")
    def answer(s, say, why=""): s.tell(do="answer", say=say, why=why); s.ask = None
    def text(s): return " | ".join(i.get("text") or f"{i.get('verb')} {i.get('what')} {i.get('right')}" for i in s.items)
def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + f": {str(seen)[:420]}", flush=True)
    if not good: wrong.append(what)
def said(): return [json.loads(x) for x in open(LOG)] if os.path.exists(LOG) else []
try:
    w = Win(); w.until(lambda: w.talk and w.talks)
    for who, model in [("Chat", "vendor/large"), ("Claude", "claude-opus-5-6")] + ([("Code", "default")] if "claude" in sys.argv else []):
        fresh(); w.new(who, model); long = 60 if who == "Code" else 25
        w.say("fix it"); w.wait(long)
        a = w.ask or {}; check(f"{who}: it reads in the folder alone, and asks before a change", a.get("what") == "change" and "+yellow = 75" in a["rows"] and "80" in open(W + "/notes.txt").read(), [a, w.text()])
        w.answer("once"); w.wait(long); a = w.ask or {}; check(f"{who}: the change is there after your Yes, and it asks before a command", a.get("what") == "run" and "yellow = 75" in open(W + "/notes.txt").read(), a)
        w.answer("once"); w.idle(long); check(f"{who}: the command ran, and the answer is complete", "3 notes.txt" in str(w.items) and w.items[-1]["text"].endswith("under load.") and w.facts["commands"] == 1 and w.facts["more"] == 1 and w.facts["files"].get("notes.txt") == "changed", [w.text(), w.facts])
        heard = len(said()); w.say("evil"); w.wait(long); a = w.ask or {}; time.sleep(0.5); check(f"{who}: nothing runs while it waits", "touch" in a.get("text", "") and not os.path.exists(W + "/evil"), a)
        w.answer("no", "keep my notes"); w.idle(long); check(f"{who}: a No stops the command, and the reason arrives", not os.path.exists(W + "/evil") and os.path.exists(W + "/notes.txt") and "You refused it" in w.text() and "keep my notes" in json.dumps(said()[heard:]), repr(w.text()[-200:]))
        w.say("secret"); w.wait(long); a = w.ask or {}; check(f"{who}: a hidden file needs a question", a.get("what") == "read" and a["text"].endswith(".env"), a); w.answer("no"); w.idle(long)
        w.say("link"); w.wait(long); a = w.ask or {}; check(f"{who}: a link that leads out of the folder needs a question", a.get("what") == "read" and a["text"].endswith("/home/outside.txt"), a); w.answer("no"); w.idle(long)
        w.say("again"); w.wait(long); w.answer("always"); ok = w.idle(long); check(f"{who}: always counts for the same command", ok and w.ask is None and "Twice the same" in w.text(), w.text()[-160:])
        w.say("slow"); w.wait(long); w.answer("once"); w.until(lambda: "begins" in str(w.items[-1]) or who == "Code" and "runs" in str(w.items) or False, 6); time.sleep(1)
        w.tell(do="stop"); w.idle(long); time.sleep(0.5); left = subprocess.run("grep -lz '^97$' /proc/[0-9]*/cmdline", shell=True, capture_output=True, text=True).stdout; check(f"{who}: Stop ends the command and all that it started", left == "" and "You stopped it." in w.text(), [left, w.text()[-120:]])
        w.say("two"); w.wait(long); w.answer("no"); w.wait(long); w.answer("once"); w.idle(long); check(f"{who}: after a stop the talk goes on, and two orders get two answers", "Both are answered" in w.text() and not os.path.exists(W + "/one") and os.path.exists(W + "/two"), w.text()[-200:]); os.path.exists(W + "/two") and os.unlink(W + "/two")
        if who == "Chat": check("Chat: memory, tokens and cost come from the provider", w.facts["limit"] == 200000 and w.facts["sent"] > 0 and w.facts["cost"] > 0, w.facts)
        if who == "Claude": check("Claude: thinking goes back unchanged, no address of others", any(b.get("type") == "thinking" and b["signature"].startswith("sig") for m in said()[-1]["body"]["messages"] if isinstance(m["content"], list) for b in m["content"]) and w.facts["limit"] == 1000000, w.facts)
        if who == "Code": check("Code: it reports its model, its memory and the cost", w.facts["model"] and w.facts["limit"] > 0 and w.facts["memory"] > 1000 and 0 < w.facts["cost"] < 1.5 and w.facts["estimate"], w.facts); keys = {x["key"] for x in said() if "/messages" in x["path"]}; check("Code: your plan is used, not a key that lies in the environment", "k-plan" in keys and "k-spare" not in keys, keys)
    if "only" in sys.argv: print("WRONG:", wrong if wrong else "nothing"); raise SystemExit(bool(wrong))
    w.new("Chat", "vendor/large"); w.say("turn"); w.wait(); check("letters that turn the text are shown", "<U+202E>" in w.ask["text"], w.ask); w.answer("no"); w.idle()
    old = w.talk; w.tell(do="new", folder=os.path.dirname(os.path.dirname(W))); w.until(lambda: w.talk != old); w.tell(do="model", partner="Chat", model="vendor/large"); w.until(lambda: w.full["partner"] == "Chat")
    open("home/work/notes.txt", "a").close(); w.say("fix it"); w.wait(); check("a folder above your home is not read without a question", (w.ask or {}).get("what") == "read", w.ask); w.tell(do="stop"); w.idle(); w.new("Chat", "vendor/large")
    w.say("hello"); w.idle(); check("a plain answer", "several parts" in w.text())
    w.say("limit"); w.idle(); check("an error of the provider is shown", w.items[-1]["kind"] == "error" and "Too many requests" in w.items[-1]["text"], w.items[-1])
    w.say("cut"); w.idle(); check("a cut answer is not taken for a whole one", w.items[-1]["kind"] == "error" and "stopped in the middle" in w.items[-1]["text"], w.items[-1])
    w.say("hello"); w.idle(); check("after an error the talk goes on", w.items[-1]["kind"] == "say")
    w.tell(do="model", partner="Claude", model="claude-opus-5-6"); w.until(lambda: w.full["partner"] == "Claude"); w.say("hello"); w.idle(); check("another provider goes on in the same talk", w.items[-1]["kind"] == "say" and "several parts" in json.dumps(said()[-1]["body"]["messages"]), w.items[-1])
    w.say("forbidden"); w.idle(); check("a refusal of the model is shown", "refused" in w.items[-1]["text"], w.items[-1])
    w.new("Strict", "old"); w.say("hello"); w.idle(); check("an older provider without tools still talks", w.items[-1]["kind"] == "say" and "cannot use tools" in w.text(), w.text())
    w.new("Wrong", "x"); w.say("hello"); w.idle(); check("a wrong key is named", "401" in w.text() and "Incorrect API key" in w.text(), w.text())
    w.new("Spare", "claude-opus-5-6"); w.say("hello"); w.idle(); check("Anthropic without a saved key takes the one of the environment", said()[-1]["key"] == "k-spare" and w.items[-1]["kind"] == "say", said()[-1]["key"])
    n = len(said()); w.new("Chat", "m"); w.tell(do="model", partner="Open", model="x"); w.until(lambda: w.notes, 4); check("an address without https gets nothing", any("no https" in x for x in w.notes) and len(said()) == n, w.notes)
    w.tell(do="models"); w.until(lambda: len(w.models) == 7, 15); check("the lists of models come from the providers", [m["name"] for m in w.models["Chat"]["rows"]] == ["vendor/large", "vendor/small"] and "401" in w.models["Wrong"].get("note", ""), w.models["Chat"])
    w.new("Chat", "m"); w.say("slow"); w.wait(); w.tell(do="seen", on=False); time.sleep(0.2); w.answer("no"); w.idle(); time.sleep(0.5); check("a hidden window sends a message to the desktop", os.path.exists("notes") and "finished" in open("notes").read())
    t, n = w.talk, len(w.items); desk.terminate(); desk.wait(); desk = subprocess.Popen([py, tool, "serve"], env=env); w = Win(); w.until(lambda: w.talks); w.tell(do="show", talk=t); w.until(lambda: w.talk == t); check("the talk is still there after a restart of the helper", len(w.items) == n, len(w.items)); w.say("hello"); w.idle(); check("and it goes on", w.items[-1]["kind"] == "say", w.items[-1])
    files = [os.path.join(d, f) for d, _, fs in os.walk("state") for f in fs]; check("talks are readable only for you, and hold no key", files and all(os.stat(f).st_mode & 0o77 == 0 for f in files) and not any(k in open(f).read() for f in files + ["config/nerv/ai.json"] for k in ("k-chat", "k-ant")), len(files))
    check("each provider got only its own key", {(x["path"].split("?")[0], x["key"]) for x in said() if "/v1/" in x["path"]} <= {("/v1/chat/completions", "k-chat"), ("/strict/v1/chat/completions", "k-chat"), ("/v1/chat/completions", "nope"), ("/v1/messages", "k-ant"), ("/v1/messages", "k-spare"), ("/v1/messages/count_tokens", "k-ant"), ("/v1/messages/count_tokens", "k-spare")}, {(x["path"], x["key"]) for x in said()})
finally:
    desk.terminate(); prov.terminate(); os.chdir("/"); shutil.rmtree(T, ignore_errors=True)
print("WRONG:", wrong if wrong else "nothing"); sys.exit(bool(wrong))
