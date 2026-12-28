# SEELE beside NERV: when it may not call by itself.
with subtest("control: a failure and an unlock give a call"):
    terminal(); lock_and_open(user("systemd-run --user -q --unit=alpha false")); until(strip, "no call"); machine.sleep(14); assert not strip()
with subtest("not behind a full screen"):
    tomorrow(); fail("delta"); machine.send_key("meta_l-f"); machine.sleep(2)
    lock_and_open(); quiet(20, "it called over a full screen"); machine.send_key("meta_l-f"); machine.sleep(2)
    lock_and_open(); until(strip, "no call after the full screen")
with subtest("the key answers the call"):
    machine.send_key("meta_l-s"); machine.wait_until_succeeds("pgrep -f '[s]eele/shell/call.qml'", timeout=20); machine.sleep(3)
    assert not strip(); machine.send_key("esc")
with subtest("calls = false: it never calls"):
    tomorrow(); fail("epsilon")
    machine.succeed("cp --remove-destination $(realpath /etc/seele/settings.json) /tmp/s; rm -f /etc/seele/settings.json; sed 's/\"calls\":true/\"calls\":false/' /tmp/s > /etc/seele/settings.json; grep -q false /etc/seele/settings.json")
    lock_and_open(); quiet(20, "it called although calls = false")
    machine.succeed("cp /tmp/s /etc/seele/settings.json"); lock_and_open(); until(strip, "control: with calls = true it must call")
