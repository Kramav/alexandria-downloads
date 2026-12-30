# Several alarms in a ring, the answers and their keys, the rows at the bottom, warnings, and the two languages.
start_all()
sign_in()
FAKE = "/home/alice/fake.json"
CALM = {"load": {"mem": 0.4, "gpu": 0.2, "cpu": 0.2}, "waits": [0, 0, 0], "faults": [None] * 3, "heat": 50, "battery": {"level": 80, "draining": False}, "disks": [{"name": "/", "use": 0.4}, {"name": "/home", "use": 0.5}],
        "failed": [], "lost": "", "firewall": True, "queue": {"line": 0}, "culprit": None}
FOUR = {"heat": 97, "culprit": {"who": "ffmpeg", "use": 0.84}, "disks": [{"name": "/", "use": 0.4}, {"name": "/home", "use": 0.965}],
        "battery": {"level": 9, "draining": True}, "queue": {"line": 6.2, "name": "clang", "copies": 212}}
def fake(**data):
    machine.succeed(f"cat > {FAKE}.new <<'X'\n{json.dumps({**CALM, **data})}\nX\nmv {FAKE}.new {FAKE}; chmod 644 {FAKE}")
def key(k): machine.send_key(k); time.sleep(1.1)
fake(); machine.succeed(user(f"systemctl --user set-environment NERV_FAKE={FAKE}; systemctl --user restart nerv-wall")); machine.sleep(8)
machine.send_key("meta_l-ret"); machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40); machine.sleep(3)
full = lambda: [(c["at"], c["size"]) for c in json.loads(machine.succeed(user("hyprctl clients -j")))]
place = full(); print("TERMINAL", place)
with subtest("control: a calm computer has no alarm, and Return is free"):
    s = wall_state(); assert not s["red"] and s["warnings"] == [] and not s["returns"], s
with subtest("the chip must be too hot for 30 seconds; a short peak is no alarm"):
    fake(heat=97); wait_state(lambda s: s["warnings"] == ["soft heat"], "no yellow"); time.sleep(12); assert not wall_state()["red"]; fake(heat=70); time.sleep(3)
    fake(heat=97); start = time.time(); wait_state(lambda s: s["alarm"], "no alarm", 45); took = time.time() - start; print(f"HOT for {took:.0f} s"); assert 27 < took < 40, took
    machine.screenshot("alarm-heat-large"); machine.sleep(8); machine.screenshot("alarm-heat-small"); s = wall_state(); assert s["z"] == 0, s
    machine.succeed(user("nerv-ctl heat.after 0; nerv-ctl heat.clear 0")); fake(); wait_state(lambda s: not s["red"], "the alarm stays")
with subtest("four alarms: one is large, and for five seconds Return still belongs to the program"):
    fake(**FOUR); s = wait_state(lambda s: len(s["ring"]) == 4, "no ring"); print("RING", s["ring"], s["guard"])
    machine.send_chars("touch /tmp/mine\n", delay=0.02); s = wall_state(); assert s["guard"] > 0 and not s["returns"], f"the test was too slow: {s}"
    machine.wait_until_succeeds("ls /tmp/mine", timeout=5); assert len(wall_state()["ring"]) == 4; machine.screenshot("ring-behind")
    s = wait_state(lambda s: s["returns"], "Return never answers", 8); order = s["ring"]
with subtest("the ring turns both ways and comes back"):
    seen = [wall_state()["alarm"]]
    for i in range(4): key("meta_l-tab"); seen.append(wall_state()["alarm"])
    print("TURN", seen); assert len(set(seen[:4])) == 4 and seen[4] == seen[0], seen
    key("meta_l-shift-tab"); assert wall_state()["alarm"] == seen[3]; key("meta_l-tab")
with subtest("minimized rows stand in the order of the ring, the most urgent first"):
    sorted_ = lambda s: s["small"] == [x for x in order if x in s["small"]]
    key("meta_l-tab"); key("meta_l-tab"); first = wall_state(); key("ret"); s = wall_state(); assert len(s["small"]) == 1 and len(s["ring"]) == 3, (first, s)
    key("meta_l-tab"); key("ret"); two = wall_state(); assert len(two["small"]) == 2 and sorted_(two), two
    machine.screenshot("ring-two-rows"); key("ret"); three = wall_state(); assert len(three["small"]) == 3 and sorted_(three), three; print("ROWS", three["small"])
    assert full() == place, f"the rows moved the terminal: {full()}, before {place}"
with subtest("the last alarm: ignored, but the wall stays red"):
    machine.send_key("meta_l-i"); [(time.sleep(0.12), machine.screenshot(f"swipe-{i}")) for i in range(5)]; time.sleep(1.5); s = wall_state(); assert s["ring"] == [] and len(s["small"]) == 3 and s["red"], s
    machine.send_chars("touch /tmp/free\n"); machine.wait_until_succeeds("ls /tmp/free", timeout=5)
    machine.screenshot("rows-terminal"); machine.send_key("meta_l-2"); machine.sleep(2); machine.screenshot("rows-wall"); machine.send_key("meta_l-1")
with subtest("the problems are solved: everything is calm again, and an alarm can come back"):
    fake(); wait_state(lambda s: not s["red"] and s["small"] == [], "the alarms stay")
    fake(heat=97); s = wait_state(lambda s: s["alarm"], "no second alarm"); assert s["ring"] == ["heat"] and full() == place, s
with subtest("an alarm without an answer minimizes itself after 15 seconds"):
    start = time.time(); wait_state(lambda s: s["small"] == ["heat"], "it stays large", 25); took = time.time() - start; print(f"ALONE after {took:.1f} s"); assert 10 < took < 20
with subtest("a warning becomes an alarm, and goes back"):
    fake(heat=88); s = wait_state(lambda s: s["warnings"] == ["soft heat"] and not s["red"], "no warning"); assert s["signals"] == [["HEAT 88 °C", "yellow"]], s
    wait_state(lambda s: s["rows"] == ["soft heat"], "no yellow row"); machine.sleep(1); machine.screenshot("warning-terminal"); time.sleep(16); s = wall_state(); assert s["brief"] == [] and s["rows"] and s["signals"], s; key("meta_l-i"); s = wall_state(); assert s["rows"] == [] and s["signals"], s
    fake(heat=97); wait_state(lambda s: s["signals"] == [["HEAT 97 °C", "red"]] and s["warnings"] == [], "the name stays yellow")
with subtest("an alarm that gets worse comes back large; an ignored one stays away until then"):
    fake(); wait_state(lambda s: not s["red"], "the alarm stays"); at = lambda use: fake(disks=[{"name": "/", "use": 0.4}, {"name": "/home", "use": use}])
    at(0.96); wait_state(lambda s: s["ring"], "no disk alarm"); key("meta_l-i"); at(0.965); time.sleep(5); assert wall_state()["ring"] == [], wall_state()
    at(0.973); s = wait_state(lambda s: s["ring"] == ["disk /home"], "the step does not bring it back"); assert s["said"] == "SECOND TIME", s; machine.sleep(1); machine.screenshot("alarm-second-time")
with subtest("Solve: a list of ways, and nothing runs without Enter"):
    machine.succeed("mkdir -p /home/alice/.local/share/Trash/files; head -c 20M /dev/zero > /home/alice/.local/share/Trash/files/old; chown -R alice /home/alice/.local"); fake(disks=[{"name": "/", "use": 0.96}]); wait_state(lambda s: s["ring"] == ["disk /"], "no alarm")
    key("meta_l-a"); s = wall_state(); assert s["page"] == "solve" and s["small"] == ["disk /"], s; machine.sleep(3); machine.screenshot("solve-disk"); machine.succeed("ls /home/alice/.local/share/Trash/files/old")
    ways = [json.loads(l) for l in machine.succeed(user("nerv-solve disk /")).splitlines()]; print("WAYS", ways); at_trash = [w["name"] for w in ways[0]["ways"]].index("Empty the trash")
    for i in range(at_trash): key("down")
    key("ret"); machine.wait_until_fails("ls /home/alice/.local/share/Trash/files/old", timeout=10); assert wall_state()["page"] == ""
with subtest("a minimized alarm says that it is still there"):
    machine.succeed(user("nerv-ctl remind.first 1")); s = wait_state(lambda s: s["reminding"] == "disk /", "no reminder", 80); machine.sleep(1); machine.screenshot("alarm-reminder")
    wait_state(lambda s: s["reminding"] == "" and s["small"] == ["disk /"], "the reminder stays", 10); machine.succeed(user("nerv-ctl remind.first start"))
with subtest("settings with the keys: at once, in the file, and back"):
    fake(); wait_state(lambda s: not s["red"], "the alarm stays"); key("meta_l-f2"); assert wall_state()["page"] == "settings"; machine.sleep(1); machine.screenshot("settings")
    key("right"); wait_state(lambda s: s["options"]["heat.yellow"] == 90, "the sensor does not hear it", 8); key("backspace"); wait_state(lambda s: s["options"]["heat.yellow"] == 85, "not back", 8); key("esc"); assert wall_state()["page"] == ""
with subtest("a red block alone is no alarm"):
    fake(load={"mem": 0.4, "gpu": 0.99, "cpu": 1}); s = wait_state(lambda s: s["magi"] == ["low", "full", "full"] and not s["red"], "not red"); assert s["ring"] == [], s
with subtest("Return is free again when the wall stops in the middle of an alarm"):
    fake(); wait_state(lambda s: not s["red"], "stays"); fake(heat=97); wait_state(lambda s: s["returns"], "no alarm", 20); machine.succeed("systemctl --user -M alice@ stop nerv-wall"); start = time.time()
    while machine.execute("ls /tmp/again")[0]:
        machine.send_chars("touch /tmp/again\n"); time.sleep(1); assert time.time() - start < 25, "Return is lost"
    print(f"RETURN free after {time.time() - start:.0f} s"); machine.succeed("systemctl --user -M alice@ start nerv-wall"); machine.sleep(8)
with subtest("pictures: all warnings, all alarms, both looks, both languages"):
    machine.send_key("meta_l-2")
    every = dict(load={"mem": 0.84, "gpu": 0.86, "cpu": 0.86}, heat=88, disks=[{"name": "/", "use": 0.4}, {"name": "/home", "use": 0.925}], battery={"level": 18, "draining": True}, failed=["nginx"], lost="wlan0", firewall=False)
    fake(**every); s = wait_state(lambda s: len(s["warnings"]) == 9, "not every warning"); print("ALL", s["warnings"]); machine.sleep(2); machine.screenshot("warnings-all")
    machine.send_key("meta_l-1"); machine.sleep(2); machine.screenshot("warnings-terminal"); assert full() == place, full(); machine.send_key("meta_l-2")
    machine.succeed(user("nerv-ctl script chinese")); wait_state(lambda s: s["script"] == "chinese", "still Japanese"); machine.sleep(2); machine.screenshot("warnings-chinese")
    machine.succeed(user("nerv-ctl look amber")); machine.sleep(3); machine.screenshot("warnings-amber")
    fake(**FOUR); wait_state(lambda s: len(s["ring"]) == 4, "no ring"); machine.sleep(1); machine.screenshot("ring-amber-chinese")
    machine.succeed(user("nerv-ctl look orange; nerv-ctl script japanese")); machine.sleep(3); machine.screenshot("ring-orange")
    for i in range(4): key("meta_l-i")
    s = wall_state(); assert s["ring"] == s["small"] == [] and s["red"], s; machine.sleep(1); machine.screenshot("ignored-all")
with subtest("the messages keep a list of the alarms, without a pop-up"):
    count = int(machine.succeed(user("swaync-client -c"))); print("ALL messages", count); assert count >= 4
    machine.fail(user("hyprctl layers | grep -q 'namespace: swaync-notification-window'")); machine.succeed(user("notify-send -a other hello")); machine.wait_until_succeeds(user("hyprctl layers | grep -q 'namespace: swaync-notification-window'"), timeout=5)
