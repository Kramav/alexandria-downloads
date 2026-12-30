# Alarm, lock, and choices that survive a restart.
SECRET = "tokzo3"      # this machine has a German keyboard, where Y and Z change places
start_all()
sign_in()
with subtest("a failed service gives one yellow warning, no alarm, and it stays until it is solved"):
    machine.execute("systemd-run --unit=demo-fault false")
    s = wait_state(lambda s: s["warnings"] == ["service demo-fault"], "no warning")
    assert s["alarm"] == "" and not s["red"] and s["signals"] == [["DEMO-FAULT FAILED", "yellow"]], s
    machine.sleep(2); machine.screenshot("warning")
    machine.sleep(12); assert wall_state()["warnings"] == ["service demo-fault"], "the warning left by itself"
    machine.succeed("systemctl reset-failed"); wait_state(lambda s: s["warnings"] == [], "the warning stays")
    machine.succeed(user("swaync-client -C"))
with subtest("lock refuses, thinks longer after each wrong try, and accepts"):
    machine.send_key("meta_l-l"); start = time.time()
    while not session_locked(): assert time.time() - start < 7, "the screen locks too late"
    print(f"LOCKED after {time.time() - start:.1f} s"); lock_ready()
    assert lock_state()["secure"]
    machine.screenshot("lock")
    assert lock_state()["layout"] == "German" and not lock_state()["caps"], lock_state()
    machine.send_key("caps_lock"); machine.sleep(2); machine.screenshot("lock-caps"); assert lock_state()["caps"], "Caps Lock does not show"
    machine.send_key("caps_lock"); machine.sleep(2); assert not lock_state()["caps"], "Caps Lock stays"
    # Every wrong try makes the MAGI think two seconds longer, and they read out the tries before.
    for n, least in enumerate((2.05, 4.05), start=1):
        machine.send_chars("wrong"); start = time.time(); machine.send_chars("\n"); time.sleep(0.8)
        machine.screenshot(f"lock-debate-{n}")
        state = lock_state()
        assert state["mode"] == "think" and abs(state["need"] - least * 1000) <= 1 and len(state["reel"]) >= 6, state
        print("REEL", state["reel"])
        assert sum("TRY " in line for who, line in state["reel"]) == n - 1 and any(line == (f"WRONG TRIES: {n - 1}" if n > 1 else "NO WRONG TRIES") for who, line in state["reel"]), state
        if n == 2: machine.sleep(1); machine.screenshot("lock-debate-2-late")
        lock_says("no"); took = time.time() - start
        print(f"LOCK: try {n} took {took:.1f} s, wanted {least}")
        assert least - 0.2 <= took < least + 5, f"the answer came after {took:.1f} seconds"
        for i in range(4): machine.screenshot(f"lock-verdict-{n}-{i}"); time.sleep(0.4)
        time.sleep(1); machine.screenshot("lock-refused" if n == 1 else "lock-refused-twice")
        state = lock_state()
        assert state["secure"] and state["tries"] == n, "a wrong password opened the lock"
        if n == 1:
            # Typing again at once must not cut the picture off from the real check.
            machine.send_chars("x"); machine.sleep(1)
            assert lock_state()["mode"] == lock_state()["shown"] == "rest", lock_state()
            machine.send_key("esc")
    lock_says("rest")
    machine.send_chars(SECRET + "\n"); machine.sleep(1)
    assert abs(lock_state()["need"] - 6050) <= 1 and lock_state()["secure"], lock_state()
    lock_says("yes")
    for i in range(9):
        machine.screenshot(f"lock-wake-{i}"); time.sleep(0.25)
    machine.wait_until_fails("pgrep -f '[l]ock.qml'", timeout=15)
    machine.sleep(2)
    assert not session_locked()
    machine.screenshot("lock-left")
with subtest("a lock by itself: short after a short time, long after a long time; a new device brings a doubt"):
    for name, back, least in (("short", 0, 2.5), ("middle", 1800, 4.5), ("long", 7200, 7.5)):
        # The clock moves instead of the test waiting for hours.
        machine.succeed(user("nerv-lock away")); lock_ready()
        if back: machine.succeed(f"date -s '+{back} seconds'")
        machine.send_chars(SECRET[:-1]); machine.sleep(1); machine.send_chars(SECRET[-1]); time.sleep(0.5); machine.send_chars("\n"); start = time.time()
        for i in range(3): machine.screenshot(f"away-{name}-{i}")
        s = lock_state(); assert abs(s["need"] + s["whole"] - least * 1000) <= 2, s
        print("AWAY", name, s["need"], s["whole"], s["reel"]); machine.wait_until_fails("pgrep -f '[l]ock.qml'", timeout=20); print(f"AWAY {name}: {time.time() - start:.1f} s")
with subtest("a fault in the drawing cannot keep a person out"):
    machine.succeed("rm -rf /tmp/broken; cp -rL /etc/nerv/shell /tmp/broken; chmod -R u+w /tmp/broken")
    machine.succeed("grep -q 'function blocks() {' /tmp/broken/kit/Auth.qml && sed -i 's/function blocks() {/function blocks() { throw new Error(\"planted\");/; s/onTriggered: a.now = .*/onTriggered: { throw new Error(\"planted\") }/' /tmp/broken/kit/Auth.qml; chmod -R a+rX /tmp/broken")
    machine.succeed(user("systemd-run --user -q --collect --unit=broken-lock quickshell -p /tmp/broken/lock.qml"))
    machine.wait_until_succeeds("pgrep -f '[b]roken/lock.qml'"); machine.sleep(6)
    assert session_locked(), "a fault in the drawing stops the lock"
    machine.send_chars("wrong\n"); machine.sleep(9); machine.screenshot("broken-drawing")
    assert session_locked()
    machine.send_chars(SECRET + "\n")
    machine.wait_until_fails("pgrep -f '[b]roken/lock.qml'", timeout=30); machine.sleep(1)
    assert not session_locked()
    assert "planted" in machine.succeed("journalctl -b -o cat _SYSTEMD_USER_UNIT=broken-lock.service")
with subtest("with motion off nobody waits"):
    machine.succeed(user("nerv-ctl motion off")); machine.send_key("meta_l-l"); lock_ready()
    machine.send_chars(SECRET + "\n"); start = time.time()
    machine.wait_until_fails("pgrep -f '[l]ock.qml'", timeout=15)
    assert time.time() - start < 6, "motion off still waits"
    machine.succeed(user("nerv-ctl motion on")); machine.sleep(2)
with subtest("a killed lock stays shut"):
    machine.send_key("meta_l-l")
    lock_ready()
    machine.succeed("pkill -KILL -f '[l]ock.qml'")
    machine.sleep(1)
    assert session_locked(), "killing the lock opened the screen"
    machine.wait_until_succeeds("pgrep -f '[h]yprlock --config'", timeout=20)
    machine.sleep(10)
    assert session_locked()
    machine.screenshot("lock-killed-second-lock")
    print(machine.execute("journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-lock.service | tail -25")[1])
    machine.send_chars(SECRET + "\n")
    machine.wait_until_fails("pgrep -f '[h]yprlock --config'", timeout=20)
    machine.sleep(2)
    assert not session_locked()
with subtest("choices survive a restart"):
    machine.succeed(user("nerv-ctl look amber; nerv-ctl clock cells"))
    machine.succeed("sync")
    machine.shutdown()
    machine.start()
    login_ready()
    machine.screenshot("login-amber-cells")
    machine.send_key("caps_lock"); machine.sleep(2); machine.screenshot("login-caps"); machine.send_key("caps_lock")
    assert "amber" in machine.succeed("cat /home/alice/.local/state/nerv/settings.json")
