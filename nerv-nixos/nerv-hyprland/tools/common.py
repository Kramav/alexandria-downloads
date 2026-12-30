# Helpers for every test. vm-test.nix puts this file in front of the others.
import json
import re
import shlex
import time

SECRET = "tokyo3"      # the keys that give the password

def user(cmd):
    env = "XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus"
    got = "export $(systemctl --user show-environment | grep -E '^(WAYLAND_DISPLAY|DISPLAY|HYPRLAND_INSTANCE_SIGNATURE|XDG_CURRENT_DESKTOP)=');"
    return f"su - alice -c {shlex.quote(f'export {env}; {got} {cmd}')}"

def lock_state():
    return json.loads(machine.succeed(user("quickshell ipc -p /etc/nerv/shell/lock.qml call lock state")))

def lock_ready():
    """The lock needs seconds to draw its first picture. Fails when it is not secure after 30 seconds."""
    machine.wait_until_succeeds("pgrep -f '[l]ock.qml'", timeout=20)
    machine.wait_until_succeeds(user("quickshell ipc -p /etc/nerv/shell/lock.qml call lock state") + " | grep -q '\"secure\":true'", timeout=30)
    machine.sleep(2)

def lock_says(mode, timeout=40):
    """Wait until the lock shows this mode. Gives back the state and the seconds that it took."""
    start = time.time()
    while True:
        s = lock_state()
        if s["mode"] == mode:
            return s, time.time() - start
        assert time.time() - start < timeout, f"the lock does not come to {mode}: {s}"
        time.sleep(0.2)

def session_locked():
    return "true" in machine.succeed(user("hyprctl -j locked"))

def login_ready():
    """The page must be on the screen: keys that come before it reach nobody."""
    from PIL import Image
    machine.wait_until_succeeds("journalctl -b -t nerv-login | grep -q 'Configuration Loaded'", timeout=90)
    start, lit = time.time(), 0
    while lit < 4000:
        assert time.time() - start < 60, "the login page does not appear"
        machine.sleep(1); machine.screenshot("login-now")
        lit = sum(v > 90 for v in Image.open(machine.out_dir / "login-now.png").convert("L").tobytes())
    print(f"LOGIN PAGE: on the screen after {time.time() - start:.1f} s, {lit} light points"); machine.sleep(2)

def loads_well():
    """A mistake in a QML file: show it now, not after 90 seconds."""
    bad = machine.execute("journalctl -b -o cat _SYSTEMD_USER_UNIT=nerv-wall.service | grep -aA3 'Failed to load' | head -5")[1]
    assert not bad, bad

def desktop_ready():
    """Wait for the picture, not for a number of seconds: a slow computer needs longer."""
    machine.wait_until_succeeds("systemctl --user -M alice@ is-active nerv-wall", timeout=60)
    machine.sleep(4); loads_well()
    for part in ("nerv-wall", "waybar"):
        machine.wait_until_succeeds(user(f"hyprctl layers | grep -q {part}"), timeout=90)
    machine.sleep(8)

def sign_in():
    login_ready()
    machine.send_chars(SECRET + "\n")
    machine.sleep(3); machine.screenshot("login-now")
    machine.wait_until_succeeds("journalctl -b -t nerv-login | grep -q create_session", timeout=15)      # else keys got lost
    desktop_ready()

def open_store():
    """The password store. At a real login the password opens it; here the checks of this file open a session without one first."""
    machine.succeed(user(f"printf {SECRET} | GNOME_KEYRING_CONTROL=/run/user/1000/keyring gnome-keyring-daemon --unlock"))

def going_down(verb):
    """Pictures of the screen while the computer powers off or restarts."""
    machine.execute(f"(sleep 1; systemctl {verb}) >/dev/null 2>&1 &")
    for i in range(12):
        time.sleep(0.5)
        try:
            machine.screenshot(f"{verb}-{i:02}")
        except Exception:
            break   # the computer is off
    machine.wait_for_shutdown()

def wall_state():
    return json.loads(machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call nerv state")))

def wait_state(test, what, timeout=30):
    """Wait until test(state) is true, and give that state back."""
    end = time.time() + timeout
    while True:
        s = wall_state()
        if test(s):
            return s
        assert time.time() < end, f"{what}: {s}"
        time.sleep(0.2)
