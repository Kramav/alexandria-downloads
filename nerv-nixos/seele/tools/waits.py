# SEELE beside NERV: appointments wait for a good moment, and survive a restart.
with subtest("it waits while the screen is locked"):
    machine.succeed("systemctl --user -M alice@ start nerv-lock"); lock_ready()
    soon("locked"); machine.succeed("systemctl --user -M alice@ start seele-due"); machine.sleep(3)
    assert "rang" not in machine.succeed(f"cat {DATES}")
    machine.send_chars("tokyo3\n"); machine.wait_until_fails("pgrep -f '[l]ock.qml'", timeout=40)
    until(strip, "it did not come after the lock"); close()
with subtest("it waits behind a full screen, and while the screen is shared"):
    machine.send_key("meta_l-ret"); machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40); machine.sleep(2)
    machine.send_key("meta_l-f"); machine.sleep(2); soon("full")
    machine.succeed("systemctl --user -M alice@ start seele-due"); machine.sleep(2); assert not strip()
    machine.send_key("meta_l-f"); machine.sleep(2)
    machine.succeed(user("systemd-run --user -q --unit=share pw-cli -m create-node adapter '{ factory.name=support.null-audio-sink media.class=Video/Source node.name=fake-share object.linger=true }'"))
    machine.sleep(3); print(machine.succeed(user("pw-dump | grep -B3 -A3 fake-share || true")))
    machine.succeed("systemctl --user -M alice@ start seele-due"); machine.sleep(2); assert not strip(), "it came while the screen was shared"
    machine.succeed("systemctl --user -M alice@ stop share"); machine.sleep(2)
    machine.succeed(user("pw-cli destroy fake-share || true"))
    until(strip, "it did not come afterwards"); close(); assert "No appointments" in machine.succeed(user("seele list"))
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
