# SEELE beside NERV: it calls by itself at most once a day, and only for something new that you did not do.
with subtest("a new computer with nothing to tell: no call, and nothing saved"):
    print(machine.succeed(user("seele")))
    quiet(15, "it called without a reason"); machine.fail(f"ls {STATE}/rung.json")
with subtest("a failure while you were away: one call after the unlock, and it takes no keys"):
    machine.send_key("meta_l-ret"); machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40)
    lock_and_open(user("systemd-run --user -q --unit=alpha false")); assert not strip()
    until(strip, "no call after the unlock"); machine.sleep(1); machine.screenshot("strip-call")
    machine.send_chars("touch /tmp/typed\n"); machine.wait_until_succeeds("ls /tmp/typed", timeout=10)
    print(machine.succeed(f"cat {STATE}/rung.json")); machine.fail(f"ls {STATE}/last.json")
    start = time.time()
    machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call nerv event '{\"id\":\"x\",\"text\":\"TEST\",\"kind\":\"strip\",\"code\":\"1\"}'"))
    time.sleep(13); assert strip(), "it left while an alert covered it"
    machine.wait_until_fails(user("hyprctl layers | grep -q 'namespace: seele-ring'"), timeout=20)
    print(f"STRIP: gone after {time.time() - start:.0f} s more")
with subtest("not twice on one day"):
    fail("beta"); lock_and_open(); quiet(20, "it called twice")
with subtest("the next day: a call only for something newer"):
    machine.succeed(f"python3 -c \"import json,time; p='{STATE}/rung.json'; d=json.load(open(p)); d.update(day='2000-01-01', time=time.time()); json.dump(d, open(p, 'w'))\"")
    lock_and_open(); quiet(20, "it called for something old")
    fail("gamma"); lock_and_open(); until(strip, "no call on the next day"); machine.sleep(14); assert not strip()
