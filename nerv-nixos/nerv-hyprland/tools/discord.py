# The Discord window with a pretend Discord: no number, not running, refused, permission, text, call, mute.
wrong = []
def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + f": {str(seen)[:400]}")
    if not good: wrong.append(what)
def win(call="state"): return machine.succeed(user(f"quickshell ipc -p /etc/nerv/shell/wall.qml call discord {call}")).strip()
def wait(test, timeout=15):
    end = time.time() + timeout
    while True:
        s = json.loads(win())
        if test(s) or time.time() > end: return s
        time.sleep(0.3)
def said(): return [json.loads(x) for x in machine.succeed("cat /tmp/discord-said 2>/dev/null || true").splitlines()]
def order(**d): return json.loads(machine.succeed("python3 -c " + shlex.quote(f"import socket\ns=socket.socket(socket.AF_UNIX); s.connect('/tmp/discord-orders'); s.sendall({(json.dumps(d) + chr(10))!r}.encode()); print(s.recv(999).decode())")))
def mode(m): machine.succeed(f"echo {m} > /tmp/discord-mode; chmod 666 /tmp/discord-mode")
start_all(); sign_in(); open_store(); mode("no")
check("closed, no helper runs", machine.execute("pgrep -f '[n]erv-discord watch'")[0] != 0)
machine.send_key("meta_l-d"); s = wait(lambda s: s["link"] == "number"); machine.sleep(1); check("without a number it says so", s["open"] and s["link"] == "number", s); machine.screenshot("discord-number")
machine.send_key("esc"); s = wait(lambda s: not s["runs"]); check("Esc closes it and ends the helper", not s["open"] and not s["runs"])
for kind, value in (("number", '{"id": "123456789012345678", "secret": "s3cret"}'), ("permission", '{"access_token": "old", "refresh_token": "old", "ends": 5}')):
    machine.succeed(user(f"printf %s {shlex.quote(value)} | timeout 60 secret-tool store --label test service nerv-discord kind {kind}"))
machine.send_key("meta_l-d"); s = wait(lambda s: s["link"] == "closed"); check("without Discord it says so", s["link"] == "closed", s["link"])
machine.succeed(user("systemd-run --user --unit=discord --setenv=PATH=/run/current-system/sw/bin pretend-discord"))
s = wait(lambda s: s["link"] == "refused"); machine.sleep(1); check("your No in Discord is shown, and it does not ask again", s["link"] == "refused" and "denied" in s["note"] and sum(x[0] == "AUTHORIZE" for x in said()) == 1, [s["link"], s["note"]]); machine.screenshot("discord-refused")
mode("yes"); machine.send_key("ret"); s = wait(lambda s: len(s["messages"]) == 5 and s["shots"] and s["faces"] == 2); machine.sleep(1); machine.screenshot("discord-text")
check("after a Yes the text of the channel is there, old to new", s["link"] == "ready" and s["channel"] == "general" and s["server"] == "Night Shift" and [m["id"] for m in s["messages"]] == list("12345"), s)
check("a name stands for a number, and letters like <b> stay letters", s["messages"][1]["text"] == "<b>Did you</b> keep the lines on? @Jun asked too." and s["messages"][4]["hit"] and not s["messages"][1]["hit"], s["messages"][1])
hosts = {x[1] for x in said() if x[0] == "web"}; check("only addresses of Discord were asked", hosts == {"discord.com", "cdn.discordapp.com"}, hosts)
check("it answers the sign of life", ["pong", {"n": 7}] in said())
order(do="write", channel="11", text="New here."); order(do="write", channel="12", text="And there."); s = wait(lambda s: len(s["messages"]) == 6 and s["fresh"])
check("a new message appears, and the other channel counts", s["messages"][-1]["text"] == "New here." and s["fresh"] == {"12": 1}, s["fresh"])
machine.send_key("down"); s = wait(lambda s: s["channel"] == "games" and not s["fresh"]); check("the down key changes the channel", s["channel"] == "games" and s["messages"] == [], s["channel"]); machine.send_key("up"); wait(lambda s: s["messages"])
order(do="join"); s = wait(lambda s: len(s["people"]) == 3); order(do="come"); order(do="speak", who=2, on=True); s = wait(lambda s: s["speaker"] and len(s["people"]) == 4)
check("a call: who is there, who is muted, who speaks", s["call"] == "Lounge" and s["speaker"] == "Tomas is speaking" and [p["mute"] for p in s["people"]] == [False, False, True, False], s["people"])
machine.screenshot("discord-text-call"); machine.send_key("v"); machine.sleep(2); machine.screenshot("discord-call")
order(do="speak", who=2, on=False); order(do="leave"); s = wait(lambda s: not s["speaker"] and len(s["people"]) == 3); check("silence, and a person who left", s["speaker"] == "" and len(s["people"]) == 3)
machine.send_key("m"); s = wait(lambda s: s["mute"]); check("M mutes you", s["mute"] and s["held"], s["held"]); machine.sleep(1); machine.screenshot("discord-muted")
machine.send_key("esc"); machine.sleep(4); s = json.loads(win()); check("a hidden window keeps you muted", not s["open"] and s["runs"] and order(do="look")["mute"] and ["mute taken back"] not in said(), s["runs"])
machine.send_key("meta_l-d"); s = wait(lambda s: s["open"]); machine.sleep(1); machine.send_key("m"); s = wait(lambda s: not s["mute"]); check("M again lets you speak", not s["mute"] and not s["held"])
machine.send_key("t"); machine.sleep(1); machine.send_key("r"); s = wait(lambda s: not s["open"]); machine.sleep(1); check("R opens the channel in Discord and leaves the screen", not s["open"] and not s["runs"] and ["SELECT_TEXT_CHANNEL", {"channel_id": "11"}, None] in said(), s["open"])
mode("no-text"); machine.succeed(user("secret-tool clear service nerv-discord kind permission")); machine.send_key("meta_l-d"); s = wait(lambda s: s["link"] == "ready" and s["people"])
check("if Discord refuses the text, the call still works", s["link"] == "ready" and not s["reads"] and s["part"] == "call" and len(s["people"]) == 3, [s["reads"], s["part"]])
machine.succeed("systemctl --user -M alice@ stop discord"); s = wait(lambda s: s["link"] == "closed"); check("Discord ends: the window says so and does not break", s["link"] == "closed" and s["people"] == [])
found = machine.execute("grep -rlaE -D skip 's3cre[t]|good:ident' /home/alice /etc/nerv/ /run/user/1000 2>/dev/null")[1].split(); told = machine.execute("journalctl -b | grep -vaE 'secret-tool|pretend' | grep -caE 's3cre[t]|good:ident'")[1].strip(); check("the secret stands in no file and in no log", found == [] and told == "0", [found, told])
bad = machine.execute("journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-wall.service | grep -aE 'parts/discord|Traceback' | sort | uniq -c | head -5")[1]; check("no complaint of the program", bad == "", bad)
assert not wrong, wrong
