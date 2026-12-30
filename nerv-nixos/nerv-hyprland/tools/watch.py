# Watch: a film with chapters, subtitles and two sound tracks, broken files, and a stream in Firefox.
# vm-test.nix sets HALF: "files" or "stream".
wrong = []

def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + (f": {seen}" if seen != "" else ""))
    if not good:
        wrong.append(what)

def deck():
    return json.loads(machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call tape state")).strip())

def until(get, test, timeout=15):
    end = time.time() + timeout
    while True:
        v = get()
        if test(v) or time.time() > end:
            return v
        time.sleep(0.3)

def used(name, seconds=8):
    """Processor time of all programs with this name, in percent of one core."""
    code = f"""import glob, os, time
def used():
    t = 0
    for p in glob.glob("/proc/[0-9]*"):
        try:
            if {name!r} in os.readlink(p + "/exe"): f = open(p + "/stat").read().rsplit(")", 1)[1].split(); t += int(f[11]) + int(f[12])
        except OSError: pass
    return t
a, b = used(), time.time(); time.sleep({seconds}); print(round((used() - a) / (time.time() - b), 1))"""
    return float(machine.succeed("python3 -c " + shlex.quote(code)))

def colors(name, box):
    from PIL import Image
    return len(Image.open(f"{machine.out_dir}/{name}.png").convert("RGB").crop(box).resize((160, 90)).getcolors(14400))

FILM = r"""mkdir -p /films && cd /films && printf '1\n00:00:01,000 --> 00:01:50,000\nThe last train left an hour ago.\n' > en.srt && printf '1\n00:00:01,000 --> 00:01:50,000\nDer letzte Zug ist weg.\n' > de.srt &&
printf ';FFMETADATA1\ntitle=The Long Evening\n[CHAPTER]\nTIMEBASE=1/1\nSTART=0\nEND=25\ntitle=The station\n[CHAPTER]\nTIMEBASE=1/1\nSTART=25\nEND=70\ntitle=The river\n[CHAPTER]\nTIMEBASE=1/1\nSTART=70\nEND=120\ntitle=Morning\n' > meta &&
ffmpeg -v error -y -f lavfi -i gradients=s=640x360:c0=0x1a2340:c1=0xd98a4a:c2=0x5a2a3a:n=3:speed=0.01:d=120:r=24 -f lavfi -i sine=440:d=120 -f lavfi -i sine=220:d=120 """

start_all()
sign_in()

if HALF == "files":
    machine.succeed(FILM + """-i en.srt -i de.srt -i meta -map 0 -map 1 -map 2 -map 3 -map 4 -map_metadata 5 -map_chapters 5 -metadata:s:a:0 language=jpn -metadata:s:a:1 language=eng -metadata:s:s:0 language=eng -metadata:s:s:1 language=ger -c:v libx264 -pix_fmt yuv420p -preset ultrafast -crf 30 -g 48 -c:a aac -c:s srt film.mkv""")
    machine.succeed(r"""cd /films && head -c 200000 /dev/urandom > noise.mp4 && : > empty.mkv && head -c $(($(stat -c %s film.mkv) / 3)) film.mkv > cut.mkv && ffmpeg -v error -y -i film.mkv -map 0 -c copy -map_metadata -1 -map_metadata:s:s:0 0:s:s:0 '{\fs200}odd\N name.mkv' && chmod -R a+rX /films""")
    # The control line of mpv is only for this test: a file with own settings, which also proves that such a file is read.
    machine.succeed(user("mkdir -p ~/.config/nerv && echo input-ipc-server=/tmp/film.sock > ~/.config/nerv/watch.conf"))
    ASK = """import json, socket, sys
k = socket.socket(socket.AF_UNIX); k.connect("/tmp/film.sock"); k.sendall((json.dumps({"command": ["get_property", sys.argv[1]]}) + "\\n").encode()); print(json.dumps(json.loads(k.makefile().readline()).get("data")))"""
    machine.succeed(f"echo {shlex.quote(ASK)} > /tmp/ask.py")
    ask = lambda p: json.loads(machine.succeed(user(f"python3 /tmp/ask.py {p}")))
    def play(file):
        machine.execute(user("pkill -f '[c]onfig-dir=/etc/nerv-watch'")); machine.execute("rm -f /tmp/film.sock"); time.sleep(0.5)
        machine.execute(user(f"setsid {file} >/tmp/film.log 2>&1 &"))
        try:
            machine.wait_until_succeeds("test -S /tmp/film.sock", timeout=20)
            machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: nerv-watch'"), timeout=20)
        except Exception:
            print(machine.execute("cat /tmp/film.log; pgrep -af mpv; ls -l /tmp /home/alice/.config/nerv")[1]); machine.screenshot("watch-no-start"); raise
    kind = machine.succeed(user("xdg-mime query default video/x-matroska")).strip()
    names = machine.succeed(user("xdg-mime query filetype /films/film.mkv")).strip()       # "video/matroska" since 2026, "video/x-matroska" before
    check("a film opens with Watch", kind == "nerv-watch.desktop" and names in ("video/matroska", "video/x-matroska"), [kind, names])
    machine.succeed("touch /tmp/before")
    play("xdg-open /films/film.mkv")
    machine.screenshot("watch-word"); machine.sleep(0.4); machine.screenshot("watch-opens")
    s = until(lambda: ask("user-data/nerv"), lambda s: s and not s["opening"])
    check("the opening ends and the film plays", not s["opening"] and ask("pause") is False, s)
    s = until(lambda: ask("user-data/nerv"), lambda s: s["bar"] == 0)
    check("the bar goes away by itself", s["bar"] == 0 and ask("sub-pos") == 100, s)
    quiet = used("mpv"); machine.screenshot("watch-film")
    # The picture of the film must be there, not only our drawing. The scene is a slow sweep of blue, wine and gold.
    seen = colors("watch-film", (300, 200, 1600, 800))
    check("the film itself is on the screen", seen > 100, f"{seen} different colors")
    machine.send_key("right"); machine.sleep(1); machine.send_key("right"); machine.sleep(1.2)
    s = [ask("user-data/nerv"), ask("time-pos"), ask("chapter"), ask("sub-pos")]
    check("a key brings the bar, the arrows jump, the subtitles make room", s[0]["bar"] == 1 and s[1] > 25 and s[2] == 1 and s[3] < 80, s)
    machine.screenshot("watch-bar")
    machine.send_key("c"); machine.send_key("a"); machine.sleep(0.6)
    s = [ask("current-tracks/sub/lang"), ask("current-tracks/audio/lang")]
    check("C and A change subtitles and sound", s == ["ger", "eng"], s)
    d = until(deck, lambda d: d["plays"])
    check("Tape sees the film", d["song"] == "The Long Evening" and d["plays"], d["song"])
    machine.send_key("spc"); machine.sleep(0.8)
    check("Space stops", ask("pause") is True)
    machine.screenshot("watch-stop")
    machine.succeed(user("nerv-ctl look amber; nerv-ctl script chinese")); machine.send_key("up"); machine.sleep(1); machine.screenshot("watch-amber")
    machine.succeed(user("nerv-ctl reset")); machine.send_key("down")
    machine.send_key("f"); machine.sleep(1.5); full = ask("fullscreen"); machine.screenshot("watch-full"); machine.send_key("esc"); machine.sleep(1)
    check("F fills the screen, Esc goes back and does not close", full is True and ask("fullscreen") is False)
    machine.send_key("spc"); machine.sleep(1)
    machine.succeed("pkill -u alice -f '[c]onfig-dir=/etc/nerv-watch'"); machine.sleep(1)
    made = machine.succeed("find /home/alice -newer /tmp/before -type f -not -path '*/nerv/settings.json*' -not -path '*/dconf/*' -not -path '*/pipewire/*' -not -path '*/wireplumber/*' | head; find /films -newer /tmp/before -type f").split("\n")
    print("FILES WRITTEN WHILE A FILM PLAYED:", made)
    check("no list of your films is written", not any(b in machine.succeed(f"cat {shlex.quote(f)}") for f in made if f for b in ("film.mkv", "Long Evening")), made)
    # --- the end, and files with faults ---
    play("nerv-film --start=112 /films/film.mkv"); machine.sleep(1); machine.send_key("spc")
    s = until(lambda: ask("eof-reached"), lambda v: v is True, 25); machine.sleep(0.6); machine.screenshot("watch-end")
    machine.send_key("ret"); machine.sleep(1.5)
    check("at the end, Enter starts again", s is True and ask("time-pos") < 4, ask("time-pos"))
    for name, words in {"noise.mp4": "unrecognized", "empty.mkv": "", "not-there.mkv": "loading failed"}.items():
        play(f"nerv-film /films/{name}"); s = until(lambda: ask("user-data/nerv"), lambda s: s and s["fault"])
        machine.sleep(0.5); machine.screenshot("watch-bad-" + name.split(".")[0])
        check(f"{name}: a clear message, and the window stays", s["fault"] != "" and words in s["fault"], s["fault"])
    play("nerv-film --start=36 /films/cut.mkv"); until(lambda: ask("eof-reached"), lambda v: v is True, 25); machine.sleep(0.6); machine.screenshot("watch-cut")
    play("nerv-film '/films/{\\fs200}odd\\N name.mkv'"); machine.sleep(1.3); machine.screenshot("watch-odd")
    machine.succeed(user("nerv-ctl motion off")); play("nerv-film /films/film.mkv"); machine.sleep(0.3)
    s = ask("user-data/nerv"); check("with motion off the film starts at once", not s["opening"] and ask("pause") is False, s)
    machine.succeed(user("nerv-ctl reset")); play("nerv-film"); machine.sleep(1.5); machine.screenshot("watch-empty")
    machine.send_key("esc"); machine.sleep(1)
    check("Esc closes the window", machine.execute("pgrep -f '[c]onfig-dir=/etc/nerv-watch'")[0] != 0)
    machine.execute(user("setsid kitty >/dev/null 2>&1 &")); machine.sleep(4); play("nerv-film --start=20 /films/film.mkv"); machine.sleep(3.6); machine.screenshot("watch-half")
    machine.execute(user("pkill -f '[c]onfig-dir=/etc/nerv-watch'")); machine.execute("rm -f /tmp/film.sock")
    machine.succeed("pkill -u alice kitty"); machine.sleep(1)
    machine.execute(user(f"setsid $(grep -o '/nix/store/[^ ]*/bin/mpv' $(readlink -f $(command -v nerv-film))) --no-config --osc=no --vo=wlshm /films/film.mkv >/dev/null 2>&1 &")); machine.sleep(7); machine.screenshot("watch-plain")
    print(f"WATCH, percent of one core while a film plays, same window size: ours {quiet}, plain mpv {used('mpv')}")
    log = machine.succeed("grep -aiE 'lua|error' /tmp/film.log || true"); check("no fault in our code", "lua" not in log.lower(), log[:300])
else:
    machine.succeed(FILM + "-map 0 -map 1 -c:v libvpx -pix_fmt yuv420p -deadline realtime -cpu-used 8 -b:v 500k -c:a libopus film.webm && chmod -R a+rX /films && touch /tmp/site.log && chmod 666 /tmp/site.log")
    machine.execute(user("setsid python3 /etc/film-site.py /films/film.webm /tmp/site.log >/dev/null 2>&1 &"))
    js = lambda code: json.loads(machine.succeed(user("python3 /etc/drive-firefox.py " + shlex.quote(code)), timeout=40))
    bar = lambda: js("return win.nervWatch ? win.nervWatch.state() : null")
    felt = lambda: machine.succeed("cat /tmp/site.log").split("\n")[:-1]
    def clear(): machine.succeed("truncate -s 0 /tmp/site.log")
    def firefox():
        machine.execute("pkill -u alice -f '[f]irefox.*marionette'"); machine.wait_until_fails("ss -ltn | grep -q 127.0.0.1:2828", timeout=30)
        prefs = 'user_pref("datareporting.policy.dataSubmissionEnabled",false);user_pref("browser.aboutwelcome.enabled",false);user_pref("dom.security.https_first",false);user_pref("media.autoplay.default",0);'
        machine.succeed(user(f"rm -rf ~/ff; mkdir ~/ff; echo {shlex.quote(prefs)} > ~/ff/user.js"))
        machine.execute(user("MOZ_REMOTE_ALLOW_SYSTEM_ACCESS=1 setsid firefox --marionette --profile /home/alice/ff http://films.example.com/ >/tmp/ff.log 2>&1 &"))
        machine.wait_until_succeeds("ss -ltn | grep -q 127.0.0.1:2828", timeout=60); machine.sleep(5)
        js("gBrowser.selectedBrowser.focus(); return 1")
    def move(dx, dy=0, n=8):
        for _ in range(n):
            machine.send_monitor_command(f"mouse_move {dx} {dy}"); time.sleep(0.03)
    mice = machine.send_monitor_command("info mice")
    machine.send_monitor_command("mouse_set " + re.search(r"Mouse #(\d+): QEMU Virtio Mouse", mice)[1])
    firefox()
    check("the site sees nothing of our style", felt()[:1] == ["page 0 1 "], felt()[:1])
    machine.send_key("p"); machine.sleep(3)
    s = bar(); check("no bar while the film is a part of the page", s is not None and not s["on"] and "play" in felt(), s)
    clear(); machine.send_key("f"); machine.sleep(0.9); machine.screenshot("watch-stream-word"); machine.sleep(3.2)
    s = bar(); check("full screen brings our bar, with time and length", s["on"] and s["mine"] and s["known"] and abs(s["known"]["length"] - 120) < 1, s)
    machine.sleep(2); clear(); move(20, 10); machine.sleep(0.5); s = bar(); machine.screenshot("watch-stream-bar")
    check("the mouse brings the bar, and the site does not feel it", s["shown"] and felt() == [], [s["shown"], felt()])
    machine.send_key("spc"); machine.sleep(1.2); s = bar(); machine.screenshot("watch-stream-stop")
    check("Space stops the film, and the site gets no key", not s["plays"] and felt() == ["pause"], felt())
    machine.send_key("spc"); machine.sleep(1); a = bar(); machine.send_key("right"); machine.sleep(1); b = bar()
    check("the arrow jumps ten seconds", any(f.startswith("seeked") for f in felt()) and not any(f.startswith("key") for f in felt()), felt())
    secs = lambda t: int(t.split(":")[0]) * 60 + int(t.split(":")[1])
    check("the time follows", 9 <= secs(b["time"]) - secs(a["time"]) <= 14, [a["time"], b["time"]])
    machine.sleep(4); s = bar(); busy = used("firefox"); check("the bar goes away by itself", not s["shown"])
    clear(); machine.send_key("s"); machine.sleep(0.4); move(6); machine.sleep(0.6); machine.screenshot("watch-stream-site"); s = bar()
    check("S gives the mouse to the site", not s["mine"] and "mouse" in felt(), [s["mine"], felt()[:3]])
    clear(); machine.send_key("spc"); machine.sleep(0.6)
    check("then the keys are for the site too", felt() == ["key  "], felt())
    machine.sleep(7); s = bar(); check("after five quiet seconds our bar has the mouse again", s["mine"], s["mine"])
    d = until(deck, lambda d: d["player"] != "", 3); check("Tape sees the stream", "irefox" in d["player"], [d["player"], d["song"]])
    machine.send_key("f"); machine.sleep(1.5); s = bar(); check("the key F of the site still leaves full screen, and the bar goes", not s["on"], s["on"])
    machine.send_key("f"); machine.sleep(3); machine.send_key("esc"); machine.sleep(1.5); check("Esc too", not bar()["on"])
    clear(); move(4); machine.succeed(user("hyprctl dispatch 'hl.dsp.cursor.move({ x = 300, y = 300 })'")); move(4); machine.sleep(0.6)
    check("in the page, the mouse belongs to the site again", "mouse" in felt(), felt()[:2])
    # --- a bar with a fault must leave the film alone ---
    machine.succeed("real=$(readlink -f /etc/nerv-firefox); echo $real > /tmp/real; rm /etc/nerv-firefox; cp -rL $real /etc/nerv-firefox; chmod -R u+w /etc/nerv-firefox")
    for name, damage in {"code": "echo 'not code {' > /etc/nerv-firefox/NervWatch.sys.mjs", "drawing": "sed -i 's/word.textContent = w.image;/nothing.here();/' /etc/nerv-firefox/NervWatch.sys.mjs", "off": "echo 'export const WATCH = false;' > /etc/nerv-firefox/options.sys.mjs"}.items():
        machine.succeed("rm -rf /etc/nerv-firefox; cp -rL $(cat /tmp/real) /etc/nerv-firefox; chmod -R u+w /etc/nerv-firefox; " + damage)
        firefox(); machine.send_key("p"); machine.sleep(2.5); machine.send_key("f"); machine.sleep(3); clear(); move(6); machine.send_key("spc"); machine.sleep(0.8)
        machine.screenshot("watch-stream-broken-" + name)
        if name == "off":
            machine.sleep(4); plain = used("firefox")
        check(f"broken {name}: the site has its mouse and keys", "mouse" in felt() and "key  " in felt(), felt()[:4])
    print(f"STREAM, percent of one core, Firefox in full screen: with our bar (away) {busy}, without our bar {plain}")
assert not wrong, wrong
