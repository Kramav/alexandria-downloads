# SEELE beside NERV on another screen size: every scene stays inside the screen. The pictures are for your eyes.
machine.succeed(user("seele done"))
for i in range(8):
    fail(f"unit{i}")
machine.succeed("systemctl --user -M alice@ start seele-ring"); until(strip, "no strip"); machine.sleep(1); machine.screenshot("1-strip")
machine.send_key("meta_l-s"); until(lambda: (page() or {}).get("t", 0) > 2.3, "no call"); machine.screenshot("2-emblem")
s = reading(); assert s["n"] == 6, s; machine.sleep(1); machine.screenshot("3-read")
machine.send_key("up"); machine.sleep(2); machine.screenshot("4-near"); machine.send_key("ret")
until(lambda: (page() or {}).get("mode") == "box", "no end"); time.sleep(0.5); machine.screenshot("5-ended")
