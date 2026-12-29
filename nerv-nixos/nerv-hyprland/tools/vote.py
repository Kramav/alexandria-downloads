# The power vote: objections, writes on a slow USB drive, Esc and Enter, and the case without the wall.
import subprocess
stick = machine.state_dir / "stick.img"
subprocess.run(["truncate", "-s", "1G", str(stick)], check=True)
start_all()
sign_in()
def ask(kind="off"):
    machine.execute(user(f"nerv-power {kind}"))
vote = lambda s: s["vote"]
def esc():
    machine.send_key("esc"); wait_state(lambda s: s["vote"] is None, "Esc does not cancel", 5)
with subtest("Esc cancels"):
    ask(); time.sleep(1.5); machine.screenshot("vote-asking"); print(vote(wall_state())); esc()
with subtest("MELCHIOR refuses while heavy work runs"):
    machine.succeed("for i in 1 2 3 4; do systemd-run -p StandardOutput=null --uid=alice --unit=load$i /run/current-system/sw/bin/yes >/dev/null; done"); machine.sleep(2)
    ask("restart"); s = wait_state(lambda s: vote(s) and vote(s)["against"], "no refusal", 12)
    assert vote(s)["against"] == "yes is still working", s
    machine.screenshot("vote-heavy"); machine.sleep(8); assert vote(wall_state())["stage"] == "vote", "it did not wait for an answer"
    esc(); machine.succeed("systemctl stop 'load*'")
with subtest("CASPER refuses when a program asks to wait"):
    machine.succeed("systemd-run --unit=hold systemd-inhibit --what=shutdown --who='Demo app' /run/current-system/sw/bin/sleep 600"); machine.sleep(1); assert "Demo app" in machine.succeed("systemd-inhibit --list")
    ask(); s = wait_state(lambda s: vote(s) and vote(s)["against"], "no refusal", 12)
    assert vote(s)["against"] == "Demo app asks to wait", s
    machine.sleep(2); machine.screenshot("vote-hold"); esc(); machine.succeed("systemctl stop hold")
with subtest("BALTHASAR waits for a slow USB drive, with an honest time"):
    disk = machine.succeed("lsblk -dno NAME,TRAN | grep usb").split()[0]
    machine.succeed(f"mkfs.ext4 -q -L STICK /dev/{disk}; udevadm trigger; udevadm settle")
    machine.wait_until_succeeds("mount | grep -q STICK", timeout=30); where = machine.succeed("findmnt -no TARGET LABEL=STICK").strip()
    machine.succeed(f"chown alice {where}; head -c 200M /dev/urandom > /tmp/big; sha256sum < /tmp/big > /root/sum; sync")
    machine.succeed(f"cp /tmp/big '{where}/big'")
    dirty = lambda: sum(int(l.split()[1]) for l in machine.succeed("grep -E '^(Dirty|Writeback):' /proc/meminfo").splitlines()) / 1024
    ask(); seen = []; end = time.time() + 90; pic = 0
    while time.time() < end:
        s = vote(wall_state()); real = dirty()
        if s["write"] and not s["wrote"]:
            seen.append((time.time(), s["write"], real))
            if s["write"]["about"] and pic < 2:
                machine.screenshot(f"vote-writing-{pic}"); pic += 1
        if s["wrote"]: break
        time.sleep(0.5)
    done = time.time()
    for t, w, real in seen[::4]: print(f"WRITE {done - t:5.1f} s before the end: {w}, kernel {real:.0f} MB")
    assert len(seen) > 8 and all(f"USB drive {disk}" == w["drive"] for _, w, _ in seen[4:]), seen
    assert all(abs(w["left"] - real) < 25 for _, w, real in seen), "MB left is not what the kernel says"
    far = [(w["about"], done - t) for t, w, _ in seen if w["about"] and done - t > 4]
    assert far and all(abs(a - b) < 0.5 * b + 3 for a, b in far), f"the time left is far off: {far}"
    machine.wait_until_fails("mount | grep -q STICK", timeout=15); machine.screenshot("vote-safe")
    for i in range(4):
        try: machine.screenshot(f"vote-stop-{i}"); time.sleep(1.2)
        except Exception: break
    machine.wait_for_shutdown()
with subtest("the file on the drive is complete after the restart"):
    machine.start(); sign_in()
    machine.wait_until_succeeds("mount | grep -q STICK", timeout=30); where = machine.succeed("findmnt -no TARGET LABEL=STICK").strip()
    machine.succeed(f"[ \"$(sha256sum < '{where}/big')\" = \"$(cat /root/sum)\" ]")
with subtest("a drive that does not answer shows NO PROGRESS, and Enter goes on"):
    print(machine.send_monitor_command("block_set_io_throttle stick 0 0 2000 0 0 0"))
    machine.succeed(f"head -c 60M /dev/urandom > '{where}/late'")
    ask("restart"); s = wait_state(lambda s: vote(s) and vote(s)["write"] and vote(s)["write"]["stuck"], "NO PROGRESS does not show", 30)
    machine.sleep(2); machine.screenshot("vote-stuck"); s = wall_state(); assert "USB drive" in vote(s)["write"]["drive"], s; esc()
    print(machine.send_monitor_command("block_set_io_throttle stick 0 0 0 0 0 0")); machine.succeed("sync")
with subtest("Enter skips the show"):
    ask("restart"); time.sleep(0.5); start = time.time(); machine.send_key("ret"); machine.wait_for_shutdown()
    print(f"ENTER: off after {time.time() - start:.1f} s")
with subtest("quick presses of Enter do not break a refusal; holding it does"):
    machine.start(); sign_in()
    machine.succeed("systemd-run --unit=hold systemd-inhibit --what=shutdown --who='Demo app' /run/current-system/sw/bin/sleep 600"); machine.sleep(1)
    ask(); time.sleep(0.5)
    for i in range(6): machine.send_key("ret"); time.sleep(0.15)
    machine.sleep(5); s = vote(wall_state()); assert s and s["stage"] == "vote" and s["against"] == "Demo app asks to wait" and s["held"] == 0, s
    machine.send_monitor_command("sendkey ret 600"); time.sleep(0.45); machine.screenshot("vote-hold-key"); machine.sleep(2)
    s = vote(wall_state()); assert s and s["stage"] == "vote" and s["against"], f"a short hold was enough: {s}"
    machine.send_monitor_command("sendkey ret 1800"); machine.wait_for_shutdown()
with subtest("without the wall, it happens directly"):
    machine.start(); sign_in()
    machine.succeed("systemctl --user -M alice@ stop nerv-wall")
    # From the menu, as a person does it: a command from outside the desktop has no right to power off.
    machine.send_key("meta_l-esc"); machine.sleep(4); machine.send_chars("Power off\n"); machine.wait_for_shutdown()
