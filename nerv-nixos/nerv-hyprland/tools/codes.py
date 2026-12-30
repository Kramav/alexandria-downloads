# Every number on the wall is compared with the system. Alerts, their advised actions, glass.
start_all()
sign_in()
field = lambda pid, n: machine.succeed(f"cat /proc/{pid}/stat").rsplit(")", 1)[1].split()[n - 3]
def task(name):
    s = wait_state(lambda s: s["task"] and s["task"]["file"] == name and not s["task"].get("other"), f"the main task is not {name}")
    return s["task"]
other = lambda: wait_state(lambda s: s["task"] and s["task"].get("other") and s["task"]["file"] != "yes", "the wall does not show another program")["task"]
with subtest("the code shows Hyprland when no window is open"):
    t = task("Hyprland")
    assert t["code"] in machine.succeed("pgrep -f '[H]yprland --'").split(), t
with subtest("a new terminal window shows its own code, and the wall shows the busiest other program"):
    machine.send_key("meta_l-ret")
    machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40); machine.sleep(3)
    machine.screenshot("terminal-code")
    t = other(); print("OTHER", t)
    assert t["file"] not in ("bash", "kitty", "Hyprland", "quickshell") and machine.succeed(f"cat /proc/{t['code']}/comm").strip()[:8] in "." + t["file"] + t["file"], t
    machine.succeed("systemd-run -p StandardOutput=null -p CPUQuota=60% --uid=alice --unit=busier /run/current-system/sw/bin/yes")
    s = wait_state(lambda s: s["task"].get("other") and s["task"]["file"] == "yes", "a clearly busier program does not take the place"); machine.screenshot("terminal-other")
    machine.succeed("systemctl stop busier"); other()
with subtest("the program in the terminal, its priority, and no secrets"):
    machine.send_chars("printf '\\033]0;SECRETTITLE\\007'; nice -n 5 tail -f /dev/null SECRETNAME\n"); machine.sleep(1)
    t = task("tail")
    assert t["code"] == machine.succeed("pgrep -f '[t]ail -f /dev/null SECRET' | tail -1").strip(), t
    assert t["priority"] == field(t["code"], 18) == "25", t
    everything = json.dumps(wall_state()) + machine.succeed(user("timeout 6 nerv-sense || true"))
    assert "SECRET" not in everything
    assert "SECRETNAME" in machine.succeed(f"cat /proc/{t['code']}/cmdline | tr '\\0' ' '")      # control: it was there to find
    machine.send_key("ctrl-c")
with subtest("heavy work"):
    machine.succeed("for i in 1 2 3 4 5 6 7 8; do systemd-run -p StandardOutput=null --uid=alice --unit=load$i /run/current-system/sw/bin/yes >/dev/null; done; for i in 1 2 3 4 5 6 7 8; do systemctl is-active load$i; done")
    start = time.time(); t = task("yes"); took = time.time() - start
    s = wait_state(lambda s: s["task"]["load"] != "low" and s["magi"][2] == "full", "the wall does not show the load")
    print(f"HEAVY: after {took:.1f} s, {s}")
    assert took > 4, "a short peak takes over the code"
    machine.sleep(1); machine.screenshot("wall-busy-behind"); machine.send_key("meta_l-2"); machine.sleep(3); machine.screenshot("wall-busy")
    machine.send_key("meta_l-1"); machine.succeed("systemctl stop 'load*'")
    other()
with subtest("the MAGI talk about a large new program, and are quiet again"):
    machine.send_key("meta_l-2"); machine.sleep(3); wait_state(lambda s: s["talk"] == [] and s["magi"] == ["low"] * 3 and not s["warnings"], "the wall does not calm down", 60)
    machine.succeed("systemd-run --uid=alice --unit=eater -E PATH=/run/current-system/sw/bin /run/current-system/sw/bin/sh -c 'head -c 700M /dev/zero | tail -c 600M | sleep 60'")
    s = wait_state(lambda s: any(l[1] == "TAIL STARTS" for l in s["talk"]), "nobody says that the program starts", 30)
    s = wait_state(lambda s: any(l[1].startswith("TAKES ") for l in s["talk"]), "nobody says how much memory it takes", 15); machine.screenshot("talk"); print("TALK:", s["talk"])
    wait_state(lambda s: s["talk"] == [], "the talk does not end", 30); machine.succeed("systemctl stop eater"); machine.send_key("meta_l-1"); machine.sleep(2); other()
with subtest("an old saved 70 becomes the new 85; a 70 that you choose now stays"):
    where = "/home/alice/.local/state/nerv/settings.json"; behind = lambda: json.loads(machine.succeed("cat " + where))["behind"]
    machine.succeed(f"""python3 - <<'X'
import json
s = json.load(open('{where}')); del s['typing']; s['behind'] = 70; open('{where}', 'w').write(json.dumps(s))
X
""")
    wait_state(lambda s: s["behind"] == 0.85, "the wall does not use the new start value")
    machine.succeed(user("nerv-ctl init")); assert behind() == 85, behind()
    machine.succeed(user("nerv-ctl behind 70")); machine.succeed(user("nerv-ctl init")); assert behind() == 70, behind()
    machine.succeed(user("nerv-ctl behind 85")); print("OLD VALUE ok")
with subtest("a warning is yellow, not red"):
    machine.send_key("meta_l-2"); wait_state(lambda s: s["magi"][2] == "low", "the processor does not calm down", 60)
    machine.succeed("for i in 1 2 3; do systemd-run $([ $i = 3 ] && echo -p CPUQuota=40%) -p StandardOutput=null --uid=alice --unit=load$i /run/current-system/sw/bin/yes; done")
    s = wait_state(lambda s: s["magi"][2] == "high", "no warning at two and a half of four processors"); print("WARNING", s["magi"])
    machine.sleep(2); machine.screenshot("wall-warning"); machine.succeed(user("nerv-ctl look amber")); machine.sleep(2); machine.screenshot("wall-warning-amber")
    machine.succeed(user("nerv-ctl look orange") + "; systemctl stop 'load*'"); machine.send_key("meta_l-1"); machine.sleep(1)
with subtest("a service that cannot start: code 203, a yellow row, and the action opens its log"):
    machine.execute("systemd-run --unit=demo-start -p Type=simple /run/current-system/sw/bin/true; systemctl reset-failed; mkdir -p /run/systemd/system; printf '[Service]\\nExecStart=/nowhere/demo\\n' > /run/systemd/system/demo203.service; systemctl daemon-reload; systemctl start demo203")
    s = wait_state(lambda s: s["rows"] == ["service demo203"], "no row for the service"); assert s["alarm"] == "", s
    real = machine.succeed("systemctl show -P ExecMainStatus demo203").strip()
    machine.sleep(1); machine.screenshot("alert-service")
    seen = json.loads([l for l in machine.succeed(user("nerv-sense --once")).splitlines() if '"alarms"' in l][0])["warnings"]
    assert real == "203" and seen[0]["code"] == real, seen
    machine.send_key("meta_l-a")
    machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: nerv-float'"), timeout=20); machine.sleep(3)
    machine.screenshot("action-log"); machine.send_key("meta_l-shift-q"); machine.succeed("systemctl reset-failed")
    wait_state(lambda s: s["rows"] == [], "the row stays")
with subtest("a failed git command"):
    machine.sleep(2)
    machine.send_chars("git -C / status\n")
    wait_state(lambda s: s["rows"] == ["event git failed"], "no row for git", 8); machine.sleep(1); machine.screenshot("alert-git")
    wait_state(lambda s: s["rows"] == [], "the row stays", 14)
    machine.send_chars("cd; git init -q demo; git -C demo status\n"); machine.sleep(2)
    assert wall_state()["warnings"] == [], "a warning for a good git command"
with subtest("network: lost gives a warning, switched off gives none"):
    machine.succeed("nmcli networking off"); machine.sleep(16)
    assert wall_state()["warnings"] == [], "a warning although the user switched it off"
    machine.succeed("nmcli networking on"); machine.wait_until_succeeds("ip route | grep -q default", timeout=30); machine.sleep(4)
    machine.succeed("ip link set eth0 down; ip link set eth1 down || true")
    s = wait_state(lambda s: "network" in s["rows"], "no warning for the lost network", 40)
    machine.sleep(1); machine.screenshot("alert-network"); machine.send_key("meta_l-a")
    machine.wait_until_succeeds("pgrep -x nmtui", timeout=20); machine.sleep(2); machine.screenshot("action-network")
    machine.send_key("meta_l-shift-q"); machine.succeed("ip link set eth0 up"); wait_state(lambda s: s["warnings"] == [], "the warning stays", 40)
say = lambda **a: machine.succeed(user(f"quickshell ipc -p /etc/nerv/shell/wall.qml call nerv event {shlex.quote(json.dumps(a))}"))
with subtest("the advised action closes a program"):
    machine.succeed("systemd-run --uid=alice --unit=victim /run/current-system/sw/bin/tail -f /dev/null")
    say(id="x", kind="band", title="TOO HOT", text="TOO HOT   96 °C", code="96", file="PROCESSOR", unit="DEGREES C", level="2", advice="CLOSE TAIL, IT USES 84%", act=["close", "tail"]); machine.sleep(2)
    machine.screenshot("alert-band"); s = wall_state(); assert s["kind"] == "band" and s["advice"] == "CLOSE TAIL, IT USES 84%", s
    machine.succeed("systemctl is-active victim"); machine.send_key("meta_l-a"); machine.sleep(3)
    machine.fail("systemctl is-active victim"); assert wall_state()["small"] == ["x"]; machine.send_key("meta_l-i"); machine.sleep(1); assert wall_state()["small"] == []
with subtest("alerts while the screen is shared, and the bar"):
    machine.fail(user("nerv-sense --shared"))
    machine.succeed(user("systemd-run --user -q --unit=share pw-cli -m create-node adapter '{ factory.name=support.null-audio-sink media.class=Video/Source node.name=fake-share object.linger=true }'")); machine.sleep(3)
    machine.succeed(user("nerv-sense --shared"))
    machine.execute("systemd-run --unit=demo-shared false"); wait_state(lambda s: s["waiting"] == 1, "the row does not wait"); machine.sleep(8)
    s = wall_state(); assert s["rows"] == [] and s["waiting"] == 1, s
    bar = json.loads(machine.succeed(user("timeout 6 nerv-sense --bar || true")).splitlines()[0]); assert "1 PROBLEM" in bar["text"] and "DEMO" not in bar["text"] + bar["tooltip"], bar
    say(id="z", kind="band", title="TOO HOT", text="TOO HOT   96 °C", code="96", advice="CLOSE TAIL, IT USES 84%", act=["close", "tail"])
    s = wait_state(lambda s: s["kind"] == "band", "an alarm must not wait", 5); assert s["advice"] == "CLOSE THE PROGRAM", s
    machine.send_key("meta_l-i"); wait_state(lambda s: s["alarm"] == "", "the alarm stays", 5)
    machine.succeed("systemctl --user -M alice@ stop share"); machine.succeed(user("pw-cli destroy fake-share || true"))
    wait_state(lambda s: s["rows"] == ["service demo-shared"], "the row does not come afterwards", 25)
    # The bar shows the same three blocks as the wall: a failed service does not color them.
    bar = json.loads(machine.succeed(user("timeout 4 nerv-sense --bar || true")).splitlines()[0]); print("BAR", bar)
    assert "DEMO-SHARED FAILED" in bar["tooltip"] and "DEMO-SHARED FAILED" in bar["text"] and ("bad" == bar["class"]) == ("full" in wall_state()["magi"]), bar
    machine.succeed("systemctl reset-failed; systemctl stop firewall"); machine.send_key("meta_l-2"); wait_state(lambda s: s["warnings"] == ["firewall"], "no warning for the firewall"); machine.sleep(2); machine.screenshot("firewall-off")
    machine.succeed("systemctl start firewall; " + user("nerv-ctl look amber")); machine.sleep(3); machine.send_key("meta_l-f1"); machine.sleep(3); machine.screenshot("keys-amber")
    machine.send_key("esc"); machine.succeed(user("nerv-ctl look orange")); machine.send_key("meta_l-1"); machine.sleep(2)
with subtest("glass on and off, and the wall behind"):
    machine.send_chars("clear\n"); machine.sleep(2); machine.screenshot("glass-on")
    seen = magi_words(machine.out_dir / "glass-on.png"); print("MAGI WORDS:", seen)
    assert min(seen) > 0.05, f"a MAGI block has no words behind the terminal: {seen}"
    machine.send_chars("cp $(readlink -f $(which bash)) a-program-with-a-very-long-name; ./a-program*\n"); machine.sleep(2)
    machine.send_chars("ls -l /etc /run/current-system/sw/bin | head -150 | cut -c1-150\n"); machine.sleep(3); machine.screenshot("glass-long-name-full-of-text")
    machine.send_chars("exit\n"); machine.sleep(1); machine.send_chars("clear\n"); machine.sleep(2)
    machine.sleep(3); machine.screenshot("glass-85")
    # The wall steps back while you type, and is back soon after.
    machine.send_chars("echo the wall steps back", delay=0.05); machine.screenshot("glass-typing"); time.sleep(4); machine.screenshot("glass-rest")
    dark, light = (brightness(machine.out_dir / f"glass-{n}.png") for n in ("typing", "rest")); print(f"BREATH: {dark:.1f} while typing, {light:.1f} at rest")
    assert dark < 0.75 * light, "the wall does not step back"
    machine.send_key("ctrl-c")
    machine.send_key("meta_l-shift-g"); machine.sleep(3); machine.screenshot("glass-off")
    assert "opacity 1" in machine.succeed("cat /home/alice/.local/state/nerv/glass.conf")
    machine.succeed(user("nerv-ctl glass on; nerv-ctl dim 80; nerv-ctl behind 100")); machine.sleep(3); machine.screenshot("glass-80-100")
    machine.succeed(user("nerv-ctl dim 50; nerv-ctl behind 85; nerv-ctl look amber")); machine.sleep(4); machine.screenshot("glass-amber")
    machine.succeed(user("nerv-ctl look orange"))
with subtest("no key press is counted while the screen is locked"):
    count = lambda: int(machine.succeed("cat /run/nerv-keys/count"))
    machine.send_key("meta_l-l"); lock_ready(); machine.sleep(1); before = count()
    machine.send_chars("tokyo3"); machine.sleep(2)
    assert count() == before, "the password was counted"
    machine.send_chars("\n"); machine.wait_until_fails("pgrep -f '[l]ock.qml'", timeout=20); machine.sleep(2)
    machine.send_chars("abc"); machine.sleep(2); assert count() == before + 3, f"{count()} after {before}"
with subtest("the action asks a program with a window to close"):
    machine.send_key("meta_l-ret"); machine.sleep(4)
    assert machine.succeed(user("hyprctl clients | grep -c 'class: kitty'")).strip() == "2"
    say(id="y", kind="band", title="TOO HOT", text="x", code="96", advice="CLOSE KITTY", act=["close", "kitty"]); machine.sleep(1)
    machine.send_key("meta_l-a")
    machine.wait_until_fails(user("hyprctl clients | grep -q 'class: kitty'"), timeout=10)
with subtest("the list of large files"):
    machine.succeed("head -c 30M /dev/zero > /home/alice/large.bin; chown alice /home/alice/large.bin")
    machine.execute(user("systemd-run --user nerv-act disk /")); machine.wait_until_succeeds("pgrep -f '[n]erv-act largest'", timeout=15); machine.sleep(5)
    machine.screenshot("action-disk")
