# Every number on the wall is compared with the system. Alerts, their advised actions, glass.
start_all()
sign_in()
field = lambda pid, n: machine.succeed(f"cat /proc/{pid}/stat").rsplit(")", 1)[1].split()[n - 3]
def task(name):
    s = wait_state(lambda s: s["task"] and s["task"]["file"] == name, f"the main task is not {name}")
    return s["task"]
with subtest("the code shows Hyprland when no window is open"):
    t = task("Hyprland")
    assert t["code"] in machine.succeed("pgrep -f '[H]yprland --'").split(), t
with subtest("a new terminal window shows its own code, and the wall shows the shell"):
    machine.send_key("meta_l-ret")
    machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40); machine.sleep(3)
    machine.screenshot("terminal-code")
    t = task("bash")
    assert t["code"] == machine.succeed("pgrep -t pts/0 -x bash | tail -1").strip() and t["mode"] == "USER", t
    assert t["priority"] == field(t["code"], 18) == "20", t
with subtest("the program in the terminal, its priority, and no secrets"):
    machine.send_chars("printf '\\033]0;SECRETTITLE\\007'; nice -n 5 tail -f /dev/null SECRETNAME\n"); machine.sleep(1)
    t = task("tail")
    assert t["code"] == machine.succeed("pgrep -f '[t]ail -f /dev/null SECRET' | tail -1").strip(), t
    assert t["priority"] == field(t["code"], 18) == "25", t
    everything = json.dumps(wall_state()) + machine.succeed(user("timeout 6 nerv-sense || true"))
    assert "SECRET" not in everything
    assert "SECRETNAME" in machine.succeed(f"cat /proc/{t['code']}/cmdline | tr '\\0' ' '")      # control: it was there to find
    machine.send_key("ctrl-c")
with subtest("graph, sync rate and heavy work"):
    calm = wait_state(lambda s: s["sync"] is not None and s["sync"] > 90, "the sync rate is low on a calm machine", 60)
    machine.send_chars("sleep 1; : 1234567890123456789012345678901234567890", delay=0.05)
    s = wait_state(lambda s: s["pilot"] > 5, "typing does not show", 5); print("PILOT", s["pilot"])
    machine.send_key("ctrl-c")
    machine.succeed("for i in 1 2 3 4 5 6 7 8; do systemd-run -p StandardOutput=null --uid=alice --unit=load$i /run/current-system/sw/bin/yes >/dev/null; done; for i in 1 2 3 4 5 6 7 8; do systemctl is-active load$i; done")
    start = time.time(); t = task("yes"); took = time.time() - start
    s = wait_state(lambda s: s["task"]["load"] != "low" and s["magi"][2] == "full" and s["sync"] < 80, "the wall does not show the load")
    print(f"HEAVY: after {took:.1f} s, {s}")
    assert took > 4, "a short peak takes over the code"
    machine.sleep(1); machine.screenshot("wall-busy-behind"); machine.send_key("meta_l-2"); machine.sleep(3); machine.screenshot("wall-busy")
    machine.send_key("meta_l-1"); machine.succeed("systemctl stop 'load*'")
    task("bash")
with subtest("a service that cannot start: code 203, and the action opens its log"):
    machine.execute("systemd-run --unit=demo-start -p Type=simple /run/current-system/sw/bin/true; systemctl reset-failed; mkdir -p /run/systemd/system; printf '[Service]\\nExecStart=/nowhere/demo\\n' > /run/systemd/system/demo203.service; systemctl daemon-reload; systemctl start demo203")
    machine.wait_until_succeeds(user("quickshell ipc -p /etc/nerv/shell/wall.qml call nerv state") + " | grep -q demo203", timeout=30)
    real = machine.succeed("systemctl show -P ExecMainStatus demo203").strip()
    machine.sleep(1); machine.screenshot("alert-service")
    seen = json.loads([l for l in machine.succeed(user("nerv-sense --once")).splitlines() if '"alarms"' in l][0])["alarms"]
    assert real == "203" and seen[0]["code"] == real and wall_state()["kind"] == "strip", seen
    machine.send_key("meta_l-a")
    machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: nerv-float'"), timeout=20); machine.sleep(3)
    machine.screenshot("action-log"); machine.send_key("meta_l-shift-q"); machine.succeed("systemctl reset-failed")
    assert wall_state()["alarm"] == ""
with subtest("a failed git command"):
    machine.sleep(2)
    machine.send_chars("git -C / status\n")
    wait_state(lambda s: s["alarm"] == "GIT FAILED: git", "no alert for git", 8); machine.sleep(1); machine.screenshot("alert-git")
    wait_state(lambda s: s["alarm"] == "", "the strip stays", 12)
    machine.send_chars("cd; git init -q demo; git -C demo status\n"); machine.sleep(2)
    assert wall_state()["alarm"] == "", "an alert for a good git command"
with subtest("network: lost gives one alert, switched off gives none"):
    machine.succeed("nmcli networking off"); machine.sleep(16)
    assert wall_state()["alarm"] == "", "an alert although the user switched it off"
    machine.succeed("nmcli networking on"); machine.wait_until_succeeds("ip route | grep -q default", timeout=30); machine.sleep(4)
    machine.succeed("ip link set eth0 down; ip link set eth1 down || true")
    s = wait_state(lambda s: s["alarm"] == "NO NETWORK", "no alert for the lost network", 40)
    machine.sleep(1); machine.screenshot("alert-network"); machine.send_key("meta_l-a")
    machine.wait_until_succeeds("pgrep -x nmtui", timeout=20); machine.sleep(2); machine.screenshot("action-network")
    machine.send_key("meta_l-shift-q"); machine.succeed("ip link set eth0 up")
with subtest("the full band"):
    event = json.dumps({"id": "x", "kind": "band", "title": "TOO HOT", "text": "PROCESSOR IS 96 °C", "code": "96", "file": "PROCESSOR", "unit": "DEGREES C", "level": "2", "advice": "CLOSE TAIL, IT USES 84%", "act": ["close", "tail"]})
    machine.succeed("systemd-run --uid=alice --unit=victim /run/current-system/sw/bin/tail -f /dev/null")
    machine.succeed(user(f"quickshell ipc -p /etc/nerv/shell/wall.qml call nerv event {shlex.quote(event)}")); machine.sleep(2)
    machine.screenshot("alert-band"); assert wall_state()["kind"] == "band"
    machine.succeed("systemctl is-active victim"); machine.send_key("meta_l-a"); machine.sleep(3)
    machine.fail("systemctl is-active victim")
with subtest("glass on and off, and the wall behind"):
    machine.send_chars("clear\n"); machine.sleep(2); machine.screenshot("glass-on")
    seen = magi_words(machine.out_dir / "glass-on.png"); print("MAGI WORDS:", seen)
    assert min(seen) > 0.05, f"a MAGI block has no words behind the terminal: {seen}"
    machine.send_chars("cp $(readlink -f $(which bash)) a-program-with-a-very-long-name; ./a-program*\n"); machine.sleep(2)
    machine.send_chars("ls -l /etc /run/current-system/sw/bin | head -150 | cut -c1-150\n"); machine.sleep(3); machine.screenshot("glass-long-name-full-of-text")
    machine.send_chars("exit\n"); machine.sleep(1); machine.send_chars("clear\n"); machine.sleep(2)
    machine.succeed(user("nerv-ctl behind 85")); machine.sleep(3); machine.screenshot("glass-85")
    machine.send_key("meta_l-shift-g"); machine.sleep(3); machine.screenshot("glass-off")
    assert "opacity 1" in machine.succeed("cat /home/alice/.local/state/nerv/glass.conf")
    machine.succeed(user("nerv-ctl glass on; nerv-ctl dim 80; nerv-ctl behind 100")); machine.sleep(3); machine.screenshot("glass-80-100")
    machine.succeed(user("nerv-ctl dim 50; nerv-ctl behind 70; nerv-ctl look amber")); machine.sleep(4); machine.screenshot("glass-amber")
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
    event = json.dumps({"id": "y", "kind": "band", "title": "TOO HOT", "text": "x", "code": "96", "advice": "CLOSE KITTY", "act": ["close", "kitty"]})
    machine.succeed(user(f"quickshell ipc -p /etc/nerv/shell/wall.qml call nerv event {shlex.quote(event)}")); machine.sleep(1)
    machine.send_key("meta_l-a")
    machine.wait_until_fails(user("hyprctl clients | grep -q 'class: kitty'"), timeout=10)
with subtest("the list of large files"):
    machine.succeed("head -c 30M /dev/zero > /home/alice/large.bin; chown alice /home/alice/large.bin")
    machine.execute(user("systemd-run --user nerv-act disk /")); machine.wait_until_succeeds("pgrep -f '[n]erv-act largest'", timeout=15); machine.sleep(5)
    machine.screenshot("action-disk")
