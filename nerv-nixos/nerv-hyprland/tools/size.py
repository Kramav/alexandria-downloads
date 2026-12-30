# The wall, the login, the warnings and several alarms on another screen size.
start_all()
login_ready()
machine.screenshot("login")
machine.send_chars("tokyo3\n")
desktop_ready()
machine.screenshot("wall")
def fake(**data):
    machine.succeed("cat > /home/alice/fake.json <<'X'\n" + json.dumps({"load": {"mem": 0.84, "gpu": 0.86, "cpu": 0.86}, "waits": [0, 0, 0], "failed": ["nginx"], "lost": "wlan0", "firewall": False,
        "queue": {"line": 0}, "culprit": None, "battery": {"level": 18, "draining": True}, "disks": [{"name": "/", "use": 0.4}, {"name": "/home", "use": 0.925}], "heat": 88, **data}) + "\nX\nchmod 644 /home/alice/fake.json")
fake(); machine.succeed(user("systemctl --user set-environment NERV_FAKE=/home/alice/fake.json; systemctl --user restart nerv-wall")); machine.sleep(10); machine.screenshot("warnings")
machine.succeed(user("nerv-ctl heat.after 0")); fake(heat=97, queue={"line": 6.2, "name": "clang", "copies": 212}, battery={"level": 9, "draining": True}); wait_state(lambda s: len(s["ring"]) == 3, "no ring")
machine.sleep(6); machine.screenshot("alarms"); machine.send_key("ret"); time.sleep(1.2); machine.send_key("ret"); machine.sleep(2); machine.screenshot("alarms-rows"); assert len(wall_state()["small"]) == 2
