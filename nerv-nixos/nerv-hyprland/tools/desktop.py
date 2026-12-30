# Login, live switches, pictures and keys.
start_all()
machine.wait_for_unit("greetd.service")
with subtest("login refuses a wrong password and accepts the right one"):
    login_ready()
    machine.screenshot("login")
    machine.send_chars("wrong\n")
    machine.sleep(3)
    machine.screenshot("login-debate")
    machine.sleep(4)
    machine.screenshot("login-refused")
    machine.fail("pgrep -f '[H]yprland --'")
    machine.sleep(5)
    machine.send_chars("tokyo3")
    machine.sleep(1)
    machine.screenshot("login-typed")
    machine.send_chars("\n")
    desktop_ready()
    machine.screenshot("wall-orange-serif")
with subtest("the desktop test script passes"):
    status, out = machine.execute(user("bash /etc/test-desktop.sh"), timeout=240)
    print(out)
    assert status == 0, "test-desktop.sh failed"
with subtest("pictures of both looks and both clocks"):
    machine.succeed(user("nerv-ctl clock cells")); machine.sleep(2); machine.screenshot("wall-orange-cells")
    for frame in ("halfway", "amber"):
        machine.succeed(user("nerv-ctl frame " + frame)); machine.sleep(3); machine.screenshot("wall-frame-" + frame)
    machine.succeed(user("nerv-ctl frame orange; nerv-ctl look amber")); machine.sleep(4); machine.screenshot("wall-amber-cells")
    machine.succeed(user("nerv-ctl clock serif")); machine.sleep(2); machine.screenshot("wall-amber-serif")
    machine.succeed(user("nerv-ctl look orange")); machine.sleep(3)
    machine.send_key("meta_l-shift-l"); machine.wait_until_succeeds(user("hyprctl layers | grep -q waybar"), timeout=30); machine.sleep(5)
    machine.screenshot("wall-orange-lines")
    assert '"lines":true' in machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call nerv state"))
    machine.send_key("meta_l-shift-l"); machine.sleep(2)
with subtest("the wall draws less behind a terminal, and stops behind a full screen"):
    def wall_cpu():
        used = lambda: int(machine.succeed("systemctl --user -M alice@ show -P CPUUsageNSec nerv-wall"))
        a = used(); machine.sleep(8); return (used() - a) / 8e7
    view = wall_cpu()
    machine.send_key("meta_l-ret")
    machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40); machine.sleep(4)
    glass = wall_cpu()
    machine.send_key("meta_l-f"); machine.sleep(3); hidden = wall_cpu()
    machine.send_key("meta_l-f"); machine.succeed(user("nerv-ctl glass off")); machine.sleep(3); solid = wall_cpu()
    machine.succeed(user("nerv-ctl glass on"))
    print(f"WALL: {view:.1f}% of one core in view, {glass:.1f}% behind glass, {hidden:.1f}% behind a full screen, {solid:.1f}% with glass off")
    # Compared with its own work in view, so that a slow host does not count as a fault.
    assert max(hidden, solid) < view / 4 and glass < view * 0.8, "the wall did not stop"
    machine.send_key("meta_l-shift-spc"); machine.sleep(2)
    machine.screenshot("wall-behind-window")
    size = json.loads(machine.succeed(user("hyprctl activewindow -j")))["size"]
    assert size[0] < 1400, f"a floating window is {size}"
    machine.send_key("meta_l-shift-q"); machine.sleep(2)
with subtest("key presses are counted, also behind a window"):
    count = lambda: int(machine.succeed("cat /run/nerv-keys/count"))
    machine.sleep(2); before = count(); machine.sleep(6)
    assert count() == before, "the counter moves with no key pressed"
    machine.send_key("meta_l-ret"); machine.sleep(6); before = count()
    for burst in (40, 15, 60):
        machine.send_chars("x" * burst, delay=0.08); machine.sleep(5)
    got = count() - before
    assert got == 115, f"115 keys typed, {got} counted"
    machine.send_key("meta_l-shift-q"); machine.sleep(5)
    machine.screenshot("wall-key-presses")
    machine.fail("su - nobody -s /bin/sh -c 'cat /run/nerv-keys/count'")
    print(machine.succeed("systemd-analyze security nerv-keys | tail -1"))
with subtest("the volume keys change the volume and show it"):
    heard = lambda: machine.succeed(user("wpctl get-volume @DEFAULT_AUDIO_SINK@")).strip()
    machine.succeed(user("wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.5; wpctl set-mute @DEFAULT_AUDIO_SINK@ 0"))
    machine.sleep(1); machine.screenshot("volume-before")
    machine.send_key("volumeup"); wait_state(lambda s: s["level"], "no volume display", 5); time.sleep(0.4); machine.screenshot("volume"); assert heard() == "Volume: 0.55", heard()
    machine.send_key("volumedown"); machine.sleep(0.3); machine.send_key("audiomute"); machine.sleep(0.8); machine.screenshot("volume-off")
    assert heard() == "Volume: 0.50 [MUTED]", heard()
    machine.send_key("audiomute"); machine.sleep(5); machine.screenshot("volume-after")
    from PIL import Image, ImageChops
    def moved(a, b):       # share of the right edge that is not the same
        pics = [Image.open(machine.out_dir / f"{n}.png").convert("L").crop((1500, 495, 1920, 650)) for n in (a, b)]
        return sum(v > 60 for v in ImageChops.difference(*pics).tobytes()) / (420 * 155)
    seen, gone = moved("volume-before", "volume"), moved("volume-before", "volume-after"); print(f"VOLUME: {seen:.4f} shown, {gone:.4f} after")
    assert seen > 0.05 and gone < seen / 3, "the volume display does not come or does not go"
with subtest("a program that wants the administrator must ask"):
    machine.send_key("meta_l-ret"); machine.sleep(5)
    def ask(): machine.send_chars("busctl call org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager RestartUnit ss nscd.service replace; echo answer $? > ~/permit\n"); machine.sleep(3)
    def answer(): machine.wait_until_succeeds("grep -q answer /home/alice/permit", timeout=30); got = machine.succeed("cat /home/alice/permit; rm /home/alice/permit").split()[1]; machine.sleep(1); return got
    ask(); machine.screenshot("permission"); assert "nscd.service" in wall_state()["permit"]; machine.send_key("esc"); assert answer() == "1", "Esc does not refuse"
    ask(); machine.send_chars("wrong-word\n"); machine.sleep(5); machine.screenshot("permission-wrong"); machine.fail("test -e /home/alice/permit")
    machine.send_chars("tokyo3\n"); assert answer() == "0", "the right password does not allow it"
    machine.send_key("meta_l-shift-q"); machine.sleep(2)
with subtest("keys work"):
    machine.send_key("print"); machine.sleep(4)
    machine.succeed("ls /home/alice/Pictures/*.png")
    machine.succeed(user("echo -n one | wl-copy >/dev/null 2>&1; sleep 1; echo -n two | wl-copy >/dev/null 2>&1; sleep 1"))
    machine.send_key("meta_l-v"); machine.wait_until_succeeds("pgrep -f '[r]ofi -theme'", timeout=30); machine.sleep(4)
    machine.screenshot("clipboard")
    machine.send_key("down"); machine.send_key("ret"); machine.sleep(2)
    got = machine.succeed(user("wl-paste | head -c 200; echo; cliphist list | head -5 | cut -c1-80"))
    assert got.split()[0] == "one", f"the clipboard menu gave the wrong text: {got}"
    machine.send_key("meta_l-shift-n"); machine.sleep(2)
    machine.succeed("systemctl --user -M alice@ is-active nerv-night")
    machine.send_key("meta_l-shift-n"); machine.sleep(2)
    machine.fail("systemctl --user -M alice@ is-active nerv-night")
    machine.send_key("meta_l-ret"); machine.sleep(5)
    machine.send_chars("fastfetch -s title:separator:os:kernel:shell:wm:theme:font:terminal:terminalfont:colors\n"); machine.sleep(5)   # no hardware names in a public picture
    machine.screenshot("terminal")
    machine.succeed("pgrep -f '[k]itty'")
    machine.send_key("meta_l-shift-t"); machine.sleep(4)
    assert "amber" in machine.succeed(user("nerv-ctl status"))
    machine.screenshot("terminal-amber")
    machine.send_key("meta_l-shift-t"); machine.sleep(2)
    machine.send_key("meta_l-spc"); machine.sleep(3); machine.screenshot("launcher")
    machine.send_key("esc")
    machine.send_key("meta_l-esc"); machine.sleep(2); machine.screenshot("power-menu")
    machine.send_key("esc"); machine.sleep(1)
    for command in json.loads(machine.succeed("cat /etc/nerv/waybar/config.json")).values():
        if not (isinstance(command, dict) and " tool " in command.get("on-click", "")): continue
        click = command["on-click"]
        if "blueman" in click: continue          # needs a Bluetooth radio; the test machine has none
        size = lambda: len(json.loads(machine.succeed(user("hyprctl clients -j"))))
        def tool(cmd, want):
            machine.succeed(user(f"systemd-run --user -q --collect -- bash -lc {shlex.quote(cmd)}"))
            for i in range(40):
                if size() == want: return
                machine.sleep(0.5)
            raise Exception(f"{cmd}: {size()} windows, not {want}")
        rest = size()
        tool(click, rest + 1); machine.sleep(1); machine.screenshot("tool-" + click.split()[2].split(".")[-1])
        tool(click, rest)                        # the same click closes it
        for way in ("esc", "meta_l-shift-q"):
            if way == "esc" and "btop" in click: continue      # btop uses Esc for its own menu
            tool(click, rest + 1); machine.sleep(1); machine.send_key(way)
            for i in range(20):
                if size() == rest: break
                machine.sleep(0.5)
            assert size() == rest, f"{way} does not close {click}"
    machine.send_key("meta_l-ret"); machine.sleep(3); rest = size(); machine.send_key("esc"); machine.sleep(2)
    assert size() == rest, "Esc closed a terminal"
    machine.send_key("meta_l-shift-q"); machine.sleep(2)
    machine.send_key("esc")
    machine.send_key("meta_l-f1"); machine.sleep(3); machine.screenshot("key-sheet")
    machine.send_key("esc"); machine.sleep(1)
    machine.send_key("meta_l-e"); machine.sleep(5); machine.screenshot("files")
    machine.send_key("meta_l-shift-q"); machine.sleep(1)
    machine.send_key("meta_l-shift-q"); machine.sleep(2)
