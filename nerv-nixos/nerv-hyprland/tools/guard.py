# Alarm, lock, and choices that survive a restart.
start_all()
sign_in()
with subtest("a failed service gives one fault cell and one alarm"):
    machine.execute("systemd-run --unit=demo-fault false")
    machine.wait_until_succeeds(user("quickshell ipc -p /etc/nerv/shell/wall.qml call nerv state") + " | grep -q 'SERVICE FAILED: demo-fault'", timeout=30)
    machine.sleep(1)
    machine.screenshot("alarm")
    machine.sleep(9)
    assert '"alarm":""' in machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call nerv state"))
    machine.screenshot("fault-cell")
    machine.sleep(12)
    assert '"alarm":""' in machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call nerv state")), "the alarm came twice"
    machine.succeed("systemctl reset-failed")
    machine.succeed(user("swaync-client -C"))
with subtest("lock refuses, accepts, and stays shut when it is killed"):
    machine.send_key("meta_l-l")
    lock_ready()
    assert lock_state()["secure"]
    machine.screenshot("lock")
    machine.send_chars("wrong\n"); machine.sleep(4)
    machine.screenshot("lock-refused")
    assert lock_state()["secure"], "a wrong password opened the lock"
    # Typing again at once must not cut the picture off from the real check.
    machine.send_chars("x"); machine.sleep(1)
    assert lock_state()["mode"] == lock_state()["shown"] == "rest", lock_state()
    machine.send_key("esc"); machine.send_chars("wrong again\n")
    for i in range(50):                      # a slow computer thinks longer; the refusal shows for 2.5 seconds
        state = lock_state()
        if state["mode"] == "no": break
        machine.sleep(0.2)
    machine.screenshot("lock-refused-twice")
    assert state["mode"] == state["shown"] == "no", f"the page does not show the refusal: {state}"
    machine.sleep(3)
    machine.send_chars("tokyo3\n"); machine.sleep(1)
    machine.screenshot("lock-accepted")
    machine.wait_until_fails("pgrep -f '[l]ock.qml'", timeout=15)
    machine.sleep(2)
    assert not session_locked()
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
    machine.send_chars("tokyo3\n")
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
    assert "amber" in machine.succeed("cat /home/alice/.local/state/nerv/settings.json")
