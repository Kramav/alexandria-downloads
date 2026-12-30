# SEELE beside NERV: the add-on hook, the key sheet, and appointments on time.
with subtest("a broken add-on does not stop the desktop or the add-ons after it"):
    machine.fail("ls /tmp/last-key"); machine.send_key("meta_l-f12")
    machine.wait_until_succeeds("ls /tmp/last-key", timeout=10)
    print(machine.succeed(user("hyprctl configerrors")))
with subtest("the key sheet lists it"):
    assert "SEELE: what happened?" in machine.succeed(user("hyprctl -j binds"))
    machine.send_key("meta_l-f1"); machine.sleep(3); machine.screenshot("key-sheet"); machine.send_key("esc")
with subtest("the settings page of NERV has a group for SEELE, and a change is one line in one file"):
    MINE = STATE + "/settings.json"
    machine.send_key("meta_l-f2"); machine.sleep(2); machine.send_key("shift-tab"); machine.sleep(1); machine.screenshot("settings")
    machine.send_key("right"); machine.wait_until_succeeds(f"grep -q '\"calls\": false' {MINE}", timeout=10); machine.sleep(1); machine.screenshot("settings-changed")
    assert "off" in machine.succeed(user("seele calls"))
    machine.send_key("backspace"); machine.wait_until_fails(f"grep -q calls {MINE}", timeout=10); machine.send_key("esc")
    assert "on" in machine.succeed(user("seele calls")); machine.fail(user("seele calls maybe"))
with subtest("an appointment comes on time, as a strip that stays until you answer"):
    machine.send_key("meta_l-ret"); machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40)
    machine.succeed(user("seele at +1m 'stop <b>working</b> & sleep'")); start = time.time()
    machine.sleep(20); assert not strip(), "too early"
    until(strip, "the appointment did not come", 90)
    print(f"APPOINTMENT: after {time.time() - start:.0f} s, wanted 60")
    machine.sleep(2); machine.screenshot("strip-appointment")
    machine.send_chars("touch /tmp/typed\n"); machine.wait_until_succeeds("ls /tmp/typed", timeout=10)      # it takes no keys
    machine.sleep(20); assert strip() and "ringing" in machine.succeed(user("seele list"))
    machine.send_key("meta_l-s"); until(lambda: (page() or {}).get("mode") == "read", "the call did not open")
    machine.sleep(2); print(page()); machine.screenshot("appointment"); machine.send_key("ret")
    until(lambda: page() is None, "the call did not close"); machine.sleep(2)
    assert not strip() and "No appointments" in machine.succeed(user("seele list"))
    machine.send_chars("exit\n")
with subtest("short words stand on the stone; hanging up in the opening keeps the appointment"):
    soon("tea"); machine.succeed("systemctl --user -M alice@ start seele-due"); until(strip, "no strip")
    machine.send_key("meta_l-s"); until(lambda: (page() or {}).get("t", 0) > 0.6, "no call"); machine.send_key("esc")
    until(lambda: page() is None, "the call did not close"); until(strip, "the strip did not come back")
    machine.send_key("meta_l-s"); until(lambda: (page() or {}).get("mode") == "read", "no call"); machine.sleep(1); machine.screenshot("appointment-short")
    machine.send_key("ret"); until(lambda: page() is None, "the call did not close")
