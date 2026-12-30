# SEELE beside NERV: the call on the screen. Pictures of every scene, and every key.
start_all()
sign_in()
STATE = "/home/alice/.local/state/seele"

def call():
    return json.loads(machine.succeed(user("quickshell ipc -p /etc/seele/shell/call.qml call seele state")))

def until(test, what, timeout=60):
    end = time.time() + timeout
    while True:
        code, out = machine.execute(user("quickshell ipc -p /etc/seele/shell/call.qml call seele state"))
        s = json.loads(out) if code == 0 else None
        if s and test(s):
            return s
        assert time.time() < end, f"{what}: {s}"
        time.sleep(0.2)

def gone():
    machine.wait_until_fails("pgrep -f '[s]eele/shell/call.qml'", timeout=40)

def saved():
    return machine.execute(f"cat {STATE}/last.json")[1]

def layer(name):
    return machine.execute(user(f"hyprctl layers | grep -q {name}"))[0] == 0

with subtest("the first hearing: SEELE calls by itself only when something happened"):
    print(machine.succeed("systemctl --user -M alice@ status seele-check || true"))
    print(machine.succeed(user("seele --json")))
with subtest("the key makes a call; a key shows everything and saves nothing"):
    machine.send_key("meta_l-ret"); machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: kitty'"), timeout=40)
    machine.send_key("meta_l-s"); until(lambda s: s["t"] > 0.5, "the box"); machine.screenshot("a1-box")
    until(lambda s: s["t"] > 2.3, "the emblem"); machine.screenshot("a2-emblem")
    until(lambda s: s["t"] > 4.6, "01"); machine.screenshot("a3-one")
    s = until(lambda s: s["mode"] == "read", "reading"); print(s); machine.sleep(1); machine.screenshot("a4-read")
    machine.send_key("esc"); time.sleep(0.6); machine.screenshot("a5-hung-up"); gone()
    assert not saved()
with subtest("planted causes speak in turn"):
    machine.succeed(user("seele done"))
    for u in ("alpha", "beta", "gamma-with-a-very-long-name-indeed"):
        machine.succeed(user(f"systemd-run --user -q --unit={u} false"))
    machine.succeed("su - alice -c 'mkdir -p ~/.config/autostart; touch ~/.config/autostart/steam.desktop; dd if=/dev/zero of=big bs=1M count=1500 status=none; sync'")
    machine.sleep(2); before = saved()
    machine.send_key("meta_l-s"); until(lambda s: s["t"] > 7.1, "the council"); machine.screenshot("b1-ring")
    s = until(lambda s: s["mode"] == "read", "reading"); assert s["n"] == 5, s; machine.sleep(1); machine.screenshot("b2-read")
    assert "true" in machine.succeed(user("swaync-client --get-inhibited")), "messages do not wait during the call"
    said = json.loads(machine.succeed(user("seele --json")))["speech"]
    for text in [said["opening"]] + [x["say"] for x in said["stones"]]:
        assert not re.search(r"(^|[.!?] )[a-z]", text), f"a sentence without a capital letter: {text}"
    assert all(x["who"] for x in said["stones"] if not x["dark"]), said["stones"]
    assert s["sub"].startswith("Gamma-with") and "gamma-with" in machine.succeed(user("seele")), s
    for i in range(4):
        machine.send_key("right")
    s = until(lambda s: s["sel"] == 4, "the last stone"); machine.send_key("right"); time.sleep(0.5); assert call()["sel"] == 4
    machine.sleep(1); machine.screenshot("b3-last-stone"); print(call())
    machine.send_key("up"); machine.sleep(2); machine.screenshot("b4-near"); machine.send_key("left"); machine.sleep(2); machine.screenshot("b5-near-next"); machine.send_key("up")
    assert saved() == before, "reading saved something"
    machine.send_key("ret"); time.sleep(0.8); machine.screenshot("b6-going-out")
    until(lambda s: s["sub"].startswith("We will"), "the last word"); time.sleep(0.3); machine.screenshot("b7-last-word")
    until(lambda s: s["mode"] == "box" and s["t"] > 0.5, "the box"); machine.screenshot("b8-ended"); gone(); assert saved() != before
    machine.sleep(1); assert "false" in machine.succeed(user("swaync-client --get-inhibited")), "messages stay away after the call"
with subtest("then all is clear; Enter during the opening saves nothing"):
    before = saved(); machine.send_key("meta_l-s"); until(lambda s: s["ready"] and s["t"] > 2, "the opening"); machine.send_key("ret")
    s = until(lambda s: s["mode"] == "read", "reading"); assert s["n"] == 0 and "All is well" in s["sub"], s
    assert saved() == before; machine.sleep(4); machine.screenshot("c1-clear"); print(call()["sub"])
    machine.send_key("meta_l-s"); time.sleep(1); assert machine.succeed("pgrep -fc '[s]eele/shell/call.qml'").strip() == "1"
with subtest("a large alert stops the talk, and Enter does nothing under it"):
    machine.succeed(user("quickshell ipc -p /etc/nerv/shell/wall.qml call nerv event '{\"id\":\"x\",\"text\":\"DISK FULL\",\"kind\":\"band\",\"code\":\"97\"}'"))
    until(lambda s: s["band"], "the band"); time.sleep(0.5); machine.screenshot("c2-band"); machine.send_key("ret"); time.sleep(1); assert call()["mode"] == "read"
    until(lambda s: not s["band"], "the band leaves"); machine.send_key("esc"); gone(); assert saved() == before
with subtest("a disk that takes no more data: the call says that nothing is saved"):
    machine.succeed(f"chattr +i {STATE}"); machine.send_key("meta_l-s"); until(lambda s: s["ready"] and s["t"] > 1.8, "open"); machine.send_key("spc"); until(lambda s: s["mode"] == "read" and s["t"] > 1, "read")
    machine.send_key("ret"); s = until(lambda s: s["mode"] == "box", "the box"); assert s["ended"].startswith("NOT SAVED"), s; machine.sleep(4); machine.screenshot("c3-not-saved")
    machine.send_key("spc"); gone(); machine.succeed(f"chattr -i {STATE}")
with subtest("the amber look, and no motion"):
    machine.succeed(user("nerv-ctl look amber")); machine.succeed(user("systemd-run --user -q --unit=delta false")); machine.sleep(2)
    machine.send_key("meta_l-s"); until(lambda s: s["mode"] == "read", "read"); machine.sleep(1); machine.screenshot("d1-amber"); machine.send_key("esc"); gone()
    machine.succeed(user("nerv-ctl look orange; nerv-ctl motion off")); machine.send_key("meta_l-s"); start = time.time(); s = until(lambda s: s["mode"] == "read", "read"); assert s["still"]
    machine.sleep(1); machine.screenshot("d2-still"); machine.send_key("esc"); gone(); machine.succeed(user("nerv-ctl motion on"))
with subtest("the large words follow the language of NERV"):
    machine.succeed(user("nerv-ctl script chinese")); machine.send_key("meta_l-s"); until(lambda s: s["t"] > 0.6, "the opening"); machine.screenshot("d4-chinese-opening")
    until(lambda s: s["mode"] == "read", "read"); machine.sleep(1); machine.screenshot("d5-chinese"); machine.send_key("esc"); gone(); machine.succeed(user("nerv-ctl script japanese"))
with subtest("a fault in the drawing: the same report as text"):
    machine.succeed("mkdir /tmp/bad; cp -rL /etc/seele/shell/. /tmp/bad; chmod -R a+rwX /tmp/bad; echo 'Broken {' >> /tmp/bad/call.qml")
    machine.succeed(user("systemd-run --user -q --unit=text -E SEELE_PAGES=/tmp/bad -E WAYLAND_DISPLAY=$WAYLAND_DISPLAY -E HYPRLAND_INSTANCE_SIGNATURE=$HYPRLAND_INSTANCE_SIGNATURE -E PATH=/run/current-system/sw/bin seele call"))
    machine.wait_until_succeeds(user("hyprctl clients | grep -q 'class: nerv-float'"), timeout=40); machine.sleep(5); machine.screenshot("d3-text"); machine.send_key("esc")
    machine.wait_until_fails(user("hyprctl clients | grep -q 'class: nerv-float'"), timeout=20)
