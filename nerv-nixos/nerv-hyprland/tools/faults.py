# Every MAGI fails in its own way. Real failures where a test machine can have them, planted readings for the rest.
start_all()
sign_in()
kinds = lambda s: s["faults"]
FAKE = "/home/alice/fake.json"
def fake(data):
    machine.succeed(f"cat > {FAKE}.new <<'X'\n{json.dumps(data)}\nX\nmv {FAKE}.new {FAKE}; chmod 644 {FAKE}")
def wall_cpu(seconds=12):
    used = lambda: int(machine.succeed("systemctl --user -M alice@ show -P CPUUsageNSec nerv-wall"))
    a, t = used(), time.time(); time.sleep(seconds); return (used() - a) / (time.time() - t) / 1e7
def look(name):
    """Two pictures, a second apart: the blocks as they are, and whether they move."""
    from PIL import Image, ImageChops
    machine.sleep(2); machine.screenshot(name); time.sleep(1); machine.screenshot(name + "-later")
    a, b = (Image.open(machine.out_dir / f"{n}.png").convert("RGB").resize((1920, 1080)).crop((900, 250, 1780, 830)) for n in (name, name + "-later"))
    return sum(1 for p in ImageChops.difference(a, b).convert("L").tobytes() if p > 40)
def see_and_close(kind, words):
    """Super+A opens the window with the details. After it closes, the block is calm."""
    machine.send_key("meta_l-a"); s = wait_state(lambda s: s["page"] == "solve", "no list of ways", 5); time.sleep(2)
    if kind == "amnesia": machine.send_key("down"); time.sleep(0.5)       # the first way closes the largest program
    machine.send_key("ret"); machine.wait_until_succeeds(user("hyprctl clients | grep -q nerv-float"), timeout=30); machine.sleep(3); machine.screenshot(f"window-{kind}")
    text = machine.succeed(user(f"nerv-sense --fault {kind}")); print("DETAILS", text); assert words in text, text
    machine.send_key("ret"); machine.wait_until_fails(user("hyprctl clients | grep -q nerv-float"), timeout=20)
    wait_state(lambda s: kind not in kinds(s), f"{kind} stays after it was seen")

with subtest("control: a healthy computer has no failure"):
    machine.wait_for_unit("nerv-watch"); s = wait_state(lambda s: len(s["faults"]) == 3, "no readings"); assert kinds(s) == ["", "", ""], s
    calm = wall_cpu()
with subtest("the list from the system log is private, and small"):
    machine.succeed(user("cat /run/nerv-watch/log")); machine.fail("su -s /bin/sh nobody -c 'cat /run/nerv-watch/log'")
    print(machine.succeed("systemd-analyze security nerv-watch | tail -1"))
with subtest("amnesia: Linux kills a program because memory runs out"):
    machine.succeed("sysctl vm.panic_on_oom=0")          # NixOS test machines stop at the first lack of memory
    machine.execute("systemd-run --wait -p MemoryMax=60M -p MemorySwapMax=0 --unit=hungry $(readlink -f /run/current-system/sw/bin/python3) -c 'x = [bytearray(10**6) for i in range(500)]'; systemctl reset-failed hungry")
    wait_state(lambda s: kinds(s)[0] == "amnesia", "no amnesia"); machine.sleep(1); machine.screenshot("amnesia-alarm")
    wait_state(lambda s: "MEMORY RAN OUT" in s["alarm"], "no alarm")
    see_and_close("amnesia", "python3")
with subtest("corruption: a file system counts an error"):
    machine.succeed("dd if=/dev/zero of=/root/disk bs=1M count=20 2>/dev/null; mkfs.ext4 -q /root/disk; mkdir -p /mnt/sick; mount -o loop /root/disk /mnt/sick; echo planted > /sys/fs/ext4/loop0/trigger_fs_error; cat /sys/fs/ext4/loop0/errors_count")
    wait_state(lambda s: kinds(s)[1] == "corruption", "no corruption")
    wait_state(lambda s: s["kind"] == "band", "damaged data is not urgent"); machine.screenshot("corruption-alert")
    see_and_close("corruption", "ext4 file system counted")
with subtest("betrayal: the graphics chip was restarted"):
    machine.succeed("echo '<3>i915 0000:00:02.0: [drm] GPU HANG: ecode 9:1:85dffffb, in planted' > /dev/kmsg")
    wait_state(lambda s: kinds(s)[1] == "betrayal", "no betrayal"); see_and_close("betrayal", "GPU HANG")
with subtest("ordinary log lines change nothing"):
    machine.succeed("echo '<3>usb 1-1: reset high-speed USB device number 2' > /dev/kmsg; echo '<3>I/O error, dev sdz, sector 0' > /dev/kmsg"); machine.sleep(8)
    assert kinds(wall_state()) == ["", "", ""], wall_state()
with subtest("a new failure comes back, also after the wall starts again"):
    machine.succeed("echo planted > /sys/fs/ext4/loop0/trigger_fs_error"); wait_state(lambda s: kinds(s)[1] == "corruption", "the second error does not count")
    machine.succeed("systemctl --user -M alice@ restart nerv-wall"); machine.sleep(8); wait_state(lambda s: kinds(s)[1] == "corruption", "the wall forgets")
    machine.succeed(user("nerv-sense --seen corruption")); wait_state(lambda s: kinds(s) == ["", "", ""], "not calm")
with subtest("a program that runs wild for ten minutes: the rule, with a clock that is moved"):
    machine.succeed("""cat > /tmp/wild.py <<'X'
import importlib.machinery, importlib.util, os
path = os.popen("command -v nerv-sense").read().strip()
l = importlib.machinery.SourceFileLoader("sense", os.path.realpath(path)); s = importlib.util.module_from_spec(importlib.util.spec_from_loader("sense", l)); l.exec_module(s)
class Now:
    near = set()
    use = {}
    def by_name(self): return self.use
t, f = Now(), s.Faults(); me = os.getpid()
t.use = {"game": (0.25, me)}                                  # 4 cores: a quarter is one whole core
assert f.wild(t, 4, 0) is None and f.wild(t, 4, 599) is None
assert f.wild(t, 4, 600) == ("game", 600)
t.near = {"game"}; assert f.wild(t, 4, 700) is None           # you use it now
t.near = set(); assert f.wild(t, 4, 800) is None              # and the time begins again
t.use = {"rustc": (0.9, me)}; f.wild(t, 4, 900); assert f.wild(t, 4, 5000) is None      # a build
t.use = {"game": (0.20, me)}; f.wild(t, 4, 6000); assert f.wild(t, 4, 9000) is None     # less than a core
t.use = {"other": (0.9, 1)}; f.wild(t, 4, 9100); assert f.wild(t, 4, 9900) is None      # not your program
print("wild ok")
G = 2**30
g = s.Faults()
def grow(sizes, free, each=30):
    g.sizes, out = [], None
    for i, size in enumerate(sizes):
        t.procs = {1: {"name": "leak", "rss": size}, 2: {"name": "steady", "rss": 3 * G}}
        out = g.grow(t, free, i * each)
    return out
up = [G + i * G // 20 for i in range(21)]                      # 1 GB more in ten minutes
assert grow(up[:20], 2 * G) is None                            # not ten minutes yet
name, left = grow(up, 2 * G); assert name == "leak" and 1190 < left < 1210, left
assert grow(up, 4 * G) is None                                 # full only after 40 minutes
assert grow(up[:10] + [G] + up[11:], 2 * G) is None            # it gave something back
assert grow([G] * 21, 2 * G) is None                           # it does not grow
print("growth ok")
q = s.Queue(); s.read = lambda path, default="", keep=s.read: "9 9 9 25/300 1" if path == "/proc/loadavg" else keep(path, default)
procs = {n: {"state": "R", "name": "bomb"} for n in range(me, me + 1)}
assert q.look(procs, 4, 0) == {"line": 0} and [q.look(procs, 4, n) for n in range(2, 61, 2)][-1]["line"] == 6.0      # 24 others on 4 cores
print("queue ok")
X
chmod 644 /tmp/wild.py"""); print(machine.succeed(user("python3 /tmp/wild.py")))
with subtest("pictures and cost of every failure, with planted readings"):
    fake({}); machine.succeed(user(f"systemctl --user set-environment NERV_FAKE={FAKE}; systemctl --user restart nerv-wall")); machine.sleep(8)
    f = lambda kind, much, red=True: {"kind": kind, "red": red, "much": much, "count": 3, "file": "demo"}
    calm_load = {"load": {"mem": 0.4, "gpu": 0.2, "cpu": 0.2}, "waits": [0, 0, 0]}
    for name, data, moves in (
        ("fault-1", {**calm_load, "faults": [f("amnesia", 0.6), f("corruption", 0.7), f("meltdown", 0.7)]}, True),
        ("fault-2", {**calm_load, "faults": [None, f("betrayal", 0.7), f("runaway", 0.5, False)]}, True),
        ("fault-3", {**calm_load, "faults": [f("growth", 0.6, False), None, None]}, True),
        ("load-warning", {"load": {"mem": 0.84, "gpu": 0.78, "cpu": 0.85}, "waits": [0, 0, 0], "faults": [None] * 3}, False),
        ("load-red", {"load": {"mem": 0.97, "gpu": 0.7, "cpu": 0.99}, "waits": [0.5, 0, 2.2], "faults": [None] * 3}, False)):
        fake(data); machine.sleep(9); machine.screenshot(name + "-alert"); [(machine.send_key("meta_l-i"), time.sleep(1.5)) for i in range(3)]; machine.sleep(6); moved = look(name); cost = wall_cpu(8)
        print(f"PICTURE {name}: {moved} points moved, {cost:.1f}% of one core; calm {calm:.1f}%")
        assert (moved > 300) == moves, f"{name}: {moved}"
        if name == "fault-1":
            machine.sleep(35); later = wall_cpu(8); print(f"PICTURE after the first minute: {later:.1f}% of one core"); assert cost < calm + 25 and later < cost + 5 and look("fault-1-slow") > 300
    machine.succeed(user("nerv-ctl look amber")); fake({**calm_load, "faults": [f("amnesia", 0.6), f("corruption", 0.7), f("meltdown", 0.7)]}); machine.sleep(4); [(machine.send_key("meta_l-i"), time.sleep(1.5)) for i in range(3)]; look("fault-amber")
    machine.succeed(user("nerv-ctl look orange; nerv-ctl motion off")); assert look("fault-still") < 300, "motion off still moves"
