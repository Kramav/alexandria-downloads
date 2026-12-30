# The music deck Tape: a real player (mpv) with songs of known loudness, and a pretend radio without an end.
# vm-test.nix sets HALF: "deck" is the first half, "wall" the second.
wrong = []

def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + (f": {seen}" if seen != "" else ""))
    if not good:
        wrong.append(what)

def tape(call="state"):
    return machine.succeed(user(f"quickshell ipc -p /etc/nerv/shell/wall.qml call tape {call}")).strip()

def deck(test=lambda s: True, timeout=12):
    """The state of the deck, as soon as test(state) is true, or at the end of the time."""
    end = time.time() + timeout
    while True:
        s = json.loads(tape())
        if test(s) or time.time() > end:
            return s
        time.sleep(0.3)

def mpv():
    return machine.succeed(user("playerctl -p mpv status")).strip()

def used(seconds=10):
    """Processor time of the wall program and of Hyprland, in percent of one core."""
    read = "cat /proc/$(pgrep -f '[s]hell/wall.qml' | head -1)/stat /proc/$(pgrep -x Hyprland || pgrep -f '[H]yprland' | head -1)/stat"
    ticks = lambda: [sum(map(int, line.rsplit(")", 1)[1].split()[11:13])) for line in machine.succeed(read).strip().split("\n")]
    a, t = ticks(), time.time(); machine.sleep(seconds); b = ticks()
    return [round((y - x) / (time.time() - t), 1) for x, y in zip(a, b)]

start_all()
sign_in()
s = json.loads(tape())
check("the deck is loaded and closed, and nothing plays", not s["open"] and s["player"] == "" and not s["plays"], s)
calm = used()
busy = still = small = back = None

machine.send_key("meta_l-m")
s = deck(lambda s: s["seen"] and s["deck"] and s["deck"]["width"] > 1500)
check("Super+M opens the deck", s["open"] and s["seen"], s["deck"])
check("without music it does not listen to the sound", not s["deck"]["listens"])
machine.sleep(1); machine.screenshot("tape-empty")

# --- a real player: first song left -12, right -30 decibels; the second is silent; the third is as loud as it can be ---
machine.succeed("mkdir -p /tmp/songs && cd /tmp/songs && "
    "ffmpeg -v error -f lavfi -i 'aevalsrc=0.2512*sin(880*PI*t)|0.0316*sin(880*PI*t):s=48000:d=228' -metadata title='Night Bus' -metadata artist='The Pale Rooms' -metadata album='Late Lines' 1.flac && "
    "ffmpeg -v error -f lavfi -i 'aevalsrc=0|0:s=48000:d=60' -metadata title='Four Rooms of Snow' -metadata artist='The Pale Rooms' 2.flac && "
    "ffmpeg -v error -f lavfi -i 'aevalsrc=0.98*sin(880*PI*t)|0.98*sin(880*PI*t):s=48000:d=90' -metadata title='A very long name of a song that has no room on any line of this deck, not even on a wide screen' -metadata artist='Loud' 3.flac && chmod -R a+rX /tmp/songs")
machine.succeed(user("systemd-run --user --unit=mpv -E PATH=/run/current-system/sw/bin mpv --no-video --no-terminal '--{' --start=74 /tmp/songs/1.flac '--}' /tmp/songs/2.flac /tmp/songs/3.flac"))
if HALF == "deck":
    s = deck(lambda s: s["plays"] and s["deck"]["trail"] > 20)
    check("a player that starts comes to the deck", s["player"] == "mpv" and s["song"] == "Night Bus" and s["artist"] == "The Pale Rooms", s)
    check("the reels stand where the song is", abs(s["length"] - 228) < 1 and s["at"] >= 74 and abs(s["part"] - s["at"] / s["length"]) < 0.01 and abs(s["deck"]["shown"] - s["part"]) < 0.02, [s["at"], s["length"], s["deck"]["shown"]])
    machine.sleep(3); t = deck()
    check("the levels are the real ones: left -12, right -30", abs(t["deck"]["level"][0] + 12) <= 2 and abs(t["deck"]["level"][1] + 30) <= 2, t["deck"]["level"])
    check("the reels turn, and the time runs", t["deck"]["turn"] != s["deck"]["turn"] and 2 < t["at"] - s["at"] < 8, [s["at"], t["at"]])
    check("the bar does not take the level meter for a microphone", "MIC" not in machine.succeed(user("timeout 8 nerv-sense --bar | tail -2 || true")))
    machine.screenshot("tape-plays")
    busy = used()

    machine.send_key("spc")
    deck(lambda s: not s["plays"])
    machine.sleep(2); s = deck(); a = s["at"]; machine.sleep(2); b = deck()["at"]
    check("Space stops the real player", mpv() == "Paused" and not s["plays"], mpv())
    check("a stopped deck does not listen, has empty levels and stands still", not s["deck"]["listens"] and s["deck"]["level"] == [-60, -60] and abs(a - b) < 0.1, s["deck"])
    machine.screenshot("tape-stopped")
    still = used()
    machine.send_key("spc")
    check("Space plays it again", deck(lambda s: s["plays"])["plays"] and mpv() == "Playing")

    machine.send_key("right"); machine.sleep(0.8); machine.screenshot("tape-winds")
    s = deck(lambda s: s["song"].startswith("Four") and s["deck"]["silence"])
    check("the right arrow starts the next song", s["song"] == "Four Rooms of Snow" and s["length"] == 60, s["song"])
    machine.sleep(3); s = deck()
    check("silence shows empty levels and an empty tape", s["plays"] and s["deck"]["silence"] and s["deck"]["level"] == [-60, -60] and s["deck"]["trail"] == 0, s["deck"])
    machine.screenshot("tape-silence")
    machine.send_key("right"); machine.sleep(4); s = deck()
    check("a loud song shows near 0", s["deck"]["level"][0] >= -2, s["deck"]["level"])
    machine.screenshot("tape-loud")
    machine.send_key("left"); s = deck(lambda s: not s["song"].startswith("A very"))
    check("the left arrow goes back", s["song"] != "" and not s["song"].startswith("A very"), s["song"])
else:
    deck(lambda s: s["plays"])
    # --- the second player ---
    # A web server that writes down which program asks, and for what.
    web = """
import http.server, subprocess
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        who = [l for l in subprocess.run(["ss", "-tnpH", "dport = 8099"], capture_output=True, text=True).stdout.splitlines() if "users" in l]
        print("GET", self.path, self.headers.get("User-Agent"), who, flush=True)
        self.send_error(404)
http.server.HTTPServer(("127.0.0.1", 8099), H).serve_forever()
"""
    machine.succeed(f"echo {shlex.quote(web)} > /tmp/web.py"); machine.execute("(python3 /tmp/web.py >/tmp/web.log 2>/dev/null &)")
    title = '<img src="http://127.0.0.1:8099/x.png"> Harbor & <b>Rain</b>'
    machine.succeed(user(f"systemd-run --user --unit=radio -p StandardOutput=file:/tmp/radio.log -p StandardError=file:/tmp/radio.err pretend-radio {shlex.quote(title)}"))
    s = deck(lambda s: len(s["players"]) == 2)
    check("both players are named, and the one that plays stays", len(s["players"]) == 2 and s["player"] == "mpv", s["players"])
    machine.send_key("down"); s = deck(lambda s: s["player"] == "Radio"); machine.sleep(2)
    check("the down arrow chooses the other player", s["player"] == "Radio" and s["song"] == title and s["length"] == 0, s)
    machine.screenshot("tape-radio")
    machine.send_key("right"); machine.sleep(1)
    check("a player without a next song gets no order", "Next" not in machine.succeed("cat /tmp/radio.log"))
    machine.send_key("audioplay"); s = deck(lambda s: not s["plays"])
    check("the play key of the keyboard drives the player of the deck, not another one", not s["plays"] and mpv() == "Playing", s["players"])
    machine.sleep(1)
    check("a title with code in it loads nothing", "GET" not in machine.succeed("cat /tmp/web.log"), machine.succeed("cat /tmp/web.log"))
    machine.send_key("meta_l-m"); deck(lambda s: not s["open"]); machine.send_key("audioplay"); machine.sleep(2)
    check("the keys work with a closed deck", json.loads(tape())["plays"], machine.succeed("cat /tmp/radio.log").split())
    machine.succeed(user("systemctl --user stop radio"))
    s = deck(lambda s: s["player"] == "mpv")
    check("a player that closes leaves the deck", s["player"] == "mpv" and len(s["players"]) == 1, s["players"])

    # --- the wall ---
    machine.succeed(user("playerctl -p mpv play")); machine.succeed(user("playerctl -p mpv previous || true")); machine.sleep(3)
    check("a closed deck does not listen", "wall" not in machine.succeed(user("pw-dump | grep -i 'peak' || true")))
    machine.screenshot("tape-wall")
    small = used()
    machine.succeed(user("nerv-ctl tape.wall off")); machine.sleep(2); machine.screenshot("tape-wall-off")
    check("the song on the wall can be switched off", json.loads(tape())["wall"] is False)
    machine.succeed(user("nerv-ctl tape.wall on"))

    # --- beside a terminal, in the other look and in Chinese ---
    machine.execute(user("setsid kitty >/dev/null 2>&1 &")); machine.sleep(5)
    machine.send_key("meta_l-m"); deck(lambda s: s["seen"] and s["deck"]); machine.sleep(3); machine.screenshot("tape-half")
    machine.succeed(user("nerv-ctl look amber; nerv-ctl script chinese")); machine.sleep(3); machine.screenshot("tape-amber")
    machine.succeed(user("nerv-ctl look orange; nerv-ctl script japanese"))
    machine.send_key("meta_l-2"); machine.sleep(2)
    s = deck()
    check("on another workspace it does not listen", s["open"] and not s["seen"] and not s["deck"]["listens"], [s["seen"], s["deck"]["listens"]])
    machine.send_key("meta_l-m"); s = deck(lambda s: s["seen"])
    check("Super+M brings it to this workspace", s["seen"])
    machine.succeed(user("systemctl --user stop mpv")); s = deck(lambda s: not s["player"])
    check("the last player closes: the deck is empty and stays", s["open"] and s["player"] == "" and s["at"] == -1, s)
    machine.send_key("esc"); check("Escape closes it", not deck(lambda s: not s["open"])["open"])
    # The closed deck must leave no work behind. The MAGI may first talk about the program that ended.
    machine.sleep(25); back = used()
    machine.sleep(5); again = used(); print("AFTER THE DECK CLOSED:", back, again)
    check("a closed deck leaves no work behind", min(back[0], again[0]) < calm[0] * 1.3 + 3, [calm, back, again])
    # A deck with a fault in it must not take the wall with it. A copy of the wall program runs for this.
    machine.succeed("cp -rL /etc/nerv/shell /tmp/shell && chmod -R u+w /tmp/shell && echo 'this is not QML {' >> /tmp/shell/parts/tape/Main.qml && chmod -R a+rX /tmp/shell")
    out = machine.execute(user("timeout 8 quickshell -p /tmp/shell/wall.qml 2>&1"))[1]
    check("a deck with a fault is left out, and the wall starts", "Configuration Loaded" in out and "parts/tape/Main.qml" in out, [l for l in out.split("\n") if "Main.qml" in l][:1])

log = machine.succeed("journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-wall.service | grep -aE 'WARN|ERROR' | grep -aE 'parts/|Tape|Deck|Reel|Small' | sort | uniq -c | head -20 || true").strip()
check("the program reports no fault in the deck", log == "", log)
check("the wall never stopped", machine.succeed(user("systemctl --user show -p NRestarts --value nerv-wall")).strip() == "0")
print(f"TAPE, percent of one core, wall program and Hyprland: calm {calm}, deck plays {busy}, deck stands {still}, only on the wall {small}, after it {back}")
assert not wrong, wrong
