# Helpers for the SEELE tests on the desktop. vm-test.nix puts this file behind NERV's common.py.
STATE = "/home/alice/.local/state/seele"
DATES = STATE + "/appointments.json"

def strip():
    return machine.execute(user("hyprctl layers | grep -q 'namespace: seele-ring'"))[0] == 0

def page():
    """The state of the call, or None when there is none. A page that is closing may give half an answer."""
    code, out = machine.execute(user("quickshell ipc -p /etc/seele/shell/call.qml call seele state"))
    try:
        return json.loads(out) if code == 0 else None
    except ValueError:
        return None

def until(test, what, timeout=60):
    end = time.time() + timeout
    while not (got := test()):
        assert time.time() < end, what
        time.sleep(0.3)
    return got

def reading():
    return until(lambda: (page() or {}).get("mode") == "read" and page(), "the call did not open")

def close():
    """Answer with the key, wait until it can be read, close it."""
    machine.send_key("meta_l-s"); reading(); machine.sleep(1); s = page()
    assert not strip(), "the strip stays under the call"
    machine.send_key("ret"); until(lambda: page() is None, "the call did not close")
    return s

def terminal():
    machine.send_key("meta_l-ret"); machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40); machine.sleep(2)

def quiet(seconds, what):
    end = time.time() + seconds
    while time.time() < end:
        assert not strip(), what
        time.sleep(0.5)

def soon(name):
    machine.succeed(user(f"seele at +60m '{name}'"))
    machine.succeed(f"sed -i 's/\"when\": [0-9.]*/\"when\": '$(date +%s)'/' {DATES}")

def lock_and_open(during="true"):
    machine.succeed("systemctl --user -M alice@ start nerv-lock"); lock_ready(); machine.succeed(during)
    machine.send_chars("tokyo3\n"); machine.wait_until_fails("pgrep -f '[l]ock.qml'", timeout=40)

def tomorrow():
    """The last call was on another day."""
    machine.succeed(f"sed -i 's/\"day\": \"[^\"]*\"/\"day\": \"2000-01-01\"/' {STATE}/rung.json")

def fail(unit):
    machine.succeed(user(f"systemd-run --user -q --unit={unit} false"))

start_all()
sign_in()
