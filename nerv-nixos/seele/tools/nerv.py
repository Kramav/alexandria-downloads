# SEELE beside NERV: the key, the key sheet, and appointments.
start_all()
sign_in()
DATES = "/home/alice/.local/state/seele/appointments.json"

def messages():
    return int(machine.succeed(user("swaync-client -c")).strip())

with subtest("a broken add-on does not stop the desktop or the add-ons after it"):
    machine.fail("ls /tmp/last-key"); machine.send_key("meta_l-f12")
    machine.wait_until_succeeds("ls /tmp/last-key", timeout=10)
    print(machine.succeed(user("hyprctl configerrors")))
with subtest("the key opens the report, Escape saves nothing, Enter marks it as read"):
    for key, saved in (("esc", False), ("ret", True)):
        machine.send_key("meta_l-s")
        machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: nerv-float'"), timeout=30); machine.sleep(6)
        machine.screenshot(f"report-{key}"); machine.send_key(key)
        machine.wait_until_fails(user("hyprctl clients | grep -q 'class: nerv-float'"), timeout=20)
        assert (machine.execute("ls /home/alice/.local/state/seele/last.json")[0] == 0) == saved
with subtest("the key sheet lists it"):
    assert "SEELE: what happened?" in machine.succeed(user("hyprctl -j binds"))
    machine.send_key("meta_l-f1"); machine.sleep(3); machine.screenshot("key-sheet"); machine.send_key("esc")
with subtest("an appointment comes on time"):
    n = messages()
    machine.succeed(user("seele at +1m 'stop <b>working</b> & sleep'")); start = time.time()
    machine.sleep(20); assert messages() == n, "too early"
    while messages() == n:
        assert time.time() - start < 90, "the appointment did not come"; time.sleep(1)
    print(f"APPOINTMENT: after {time.time() - start:.0f} s, wanted 60")
    machine.sleep(25); machine.screenshot("appointment")      # it must still be there after the time of a normal message
    assert "true" in machine.succeed(user("hyprctl layers | grep -q swaync-notification && echo true"))
    assert "No appointments" in machine.succeed(user("seele list"))
def soon(name):
    machine.succeed(user(f"seele at +60m '{name}'"))
    machine.succeed(f"sed -i 's/\"when\": [0-9.]*/\"when\": '$(date +%s)'/' {DATES}")
with subtest("it waits while the screen is locked"):
    n = messages(); machine.succeed("systemctl --user -M alice@ start nerv-lock"); lock_ready()
    soon("locked"); machine.succeed("systemctl --user -M alice@ start seele-due"); machine.sleep(3)
    assert messages() == n and "locked" in machine.succeed(f"cat {DATES}")
    machine.send_chars("tokyo3\n"); machine.wait_until_fails("pgrep -f '[l]ock.qml'", timeout=40)
    machine.wait_until_succeeds(f"! grep -q locked {DATES}", timeout=60)
    assert messages() == n + 1
with subtest("it waits behind a full screen, and while the screen is shared"):
    machine.send_key("meta_l-ret"); machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40); machine.sleep(2)
    machine.send_key("meta_l-f"); machine.sleep(2); n = messages(); soon("full")
    machine.succeed("systemctl --user -M alice@ start seele-due"); assert messages() == n
    machine.send_key("meta_l-f"); machine.sleep(2)
    machine.succeed(user("systemd-run --user -q --unit=share pw-cli -m create-node adapter '{ factory.name=support.null-audio-sink media.class=Video/Source node.name=fake-share object.linger=true }'"))
    machine.sleep(3); print(machine.succeed(user("pw-dump | grep -B3 -A3 fake-share || true")))
    machine.succeed("systemctl --user -M alice@ start seele-due"); assert messages() == n, "it came while the screen was shared"
    machine.succeed("systemctl --user -M alice@ stop share"); machine.sleep(2)
    machine.succeed(user("pw-cli destroy fake-share || true"))
    machine.wait_until_succeeds(f"! grep -q full {DATES}", timeout=60); assert messages() == n + 1
with subtest("appointments survive a restart, and a missed one opens the next hearing"):
    machine.succeed(user("seele at +3h later")); machine.succeed(user("seele at +2h missed-one"))
    machine.succeed("python3 - <<'P'\nimport json\np='" + DATES + "'\nd=json.load(open(p))\nd[0]['when']-=9000\njson.dump(d,open(p,'w'))\nP")
    machine.succeed(f"chown alice: {DATES}; sync"); machine.shutdown(); machine.start(); sign_in()
    print(machine.succeed(user("seele list")))
    machine.succeed("systemctl --user -M alice@ is-active seele-next.timer")
    r = json.loads(machine.succeed(user("seele --json")))
    assert r["findings"][0]["title"] == "missed-one" and not r["clear"], r["findings"]
    machine.succeed(user("seele done")); assert "missed-one" not in machine.succeed(f"cat {DATES}")
    machine.succeed(user("seele cancel 1")); machine.fail("systemctl --user -M alice@ is-active seele-next.timer")
