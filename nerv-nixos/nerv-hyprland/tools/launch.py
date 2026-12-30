# Launch with a pretend Steam: complete, half-loaded, damaged and tool entries, a start, a refusal, and a restart of the wall.
wrong = []
def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + f": {str(seen)[:300]}")
    if not good: wrong.append(what)
def launch(call="state"): return machine.succeed(user(f"quickshell ipc -p /etc/nerv/shell/wall.qml call launch {call}")).strip()
def wait(test, timeout=20):
    end = time.time() + timeout
    while True:
        s = json.loads(launch())
        if test(s) or time.time() > end: return s
        time.sleep(0.3)
start_all(); sign_in()
machine.send_key("meta_l-g"); s = wait(lambda s: s["open"] and s["view"]); machine.sleep(2)
check("without Steam files, it says so and does not break", s["open"] and s["games"] == [] and s["steam"] == "", s); machine.screenshot("launch-none")
apps = "/home/alice/.local/share/Steam/steamapps"
def game(app, name, flags=4, more="", folder=True, raw=None):
    text = raw if raw is not None else f'"AppState"\n{{\n "appid" "{app}"\n "name" "{name}"\n "StateFlags" "{flags}"\n "installdir" "{name}"\n "SizeOnDisk" "15200000000"\n {more}\n}}\n'
    machine.succeed(user(f"mkdir -p '{apps}/common/{name if folder else ''}' && printf %s {shlex.quote(text)} > {apps}/appmanifest_{app}.acf"))
game(1145360, "Hades", more='"LastPlayed" "1797400000"'); game(620, "Portal 2", 1026, '"BytesToDownload" "100" "BytesDownloaded" "38" "LastPlayed" "1797300000"')
game(504230, "Celeste", more='"LastPlayed" "1797200000"'); game(1493710, "Proton Experimental"); game(228980, "Steamworks Common Redistributables"); game(99, "", raw='"AppState" { "appid" "99" "na', folder=False)
before = machine.succeed(f"cd {apps} && sha256sum *.acf")
s = wait(lambda s: len(s["games"]) == 4, 12); g = {x["id"]: x for x in s["games"]}
check("the games are there, the tools of Steam are not", set(g) == {"1145360", "620", "504230", "99"}, list(g))
check("a complete game can start, a half-loaded and a damaged one cannot", g["1145360"]["ready"] and not g["620"]["ready"] and g["620"]["part"] == 0.38 and not g["99"]["ready"] and g["99"]["damaged"], g)
machine.sleep(1); machine.screenshot("launch-pick")
machine.send_key("right"); machine.sleep(1); check("Enter does nothing on a half-loaded game", launch("start") == "not possible" and json.loads(launch())["at"] == 1, launch())
machine.screenshot("launch-half"); machine.send_key("left"); machine.sleep(1)
machine.send_key("ret"); s = wait(lambda s: s["waited"] >= 2); machine.sleep(1); machine.screenshot("launch-climb")
check("Enter starts it, and the shaft is open", s["state"] == "start" and s["view"]["locks"] >= 1, s)
s = wait(lambda s: s["state"] == "idle" and not s["open"], 40)
here = lambda: "game-1145360" in machine.succeed(user("hyprctl -j clients"))
check("the window of the game ends the climb, and Launch leaves the screen", here() and not s["open"], s["state"]); machine.sleep(1); machine.screenshot("launch-game")
said = machine.succeed("cat /tmp/steam-said"); check("Steam got the one right order", said.split() == ["-silent", "steam://rungameid/1145360"], said)
machine.succeed("systemctl --user -M alice@ restart nerv-wall"); machine.sleep(8)
check("a restart of the wall does not end the game", here())
machine.send_key("meta_l-g"); s = wait(lambda s: s["open"] and s["games"]); machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call launch start"))
s = wait(lambda s: s["state"] == "idle" and not s["open"], 20); check("a game that runs is not started twice", machine.succeed("cat /tmp/steam-said") == said and not s["open"])
machine.send_key("meta_l-g"); wait(lambda s: s["view"]); machine.sleep(1); machine.send_key("esc"); s = wait(lambda s: not s["open"]); check("Esc closes it", not s["open"])
check("no file of Steam was changed", machine.succeed(f"cd {apps} && sha256sum *.acf") == before)
bad = machine.execute("journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-wall.service | grep -aE 'parts/launch.*(Error|Unable|undefined)' | sort | uniq -c | head -5")[1]; check("no complaint of the program", bad == "", bad)
assert not wrong, wrong
