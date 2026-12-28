# SEELE without NERV: planted causes must appear, and "clear" may stand only where it is true.
start_all()
machine.wait_for_unit("multi-user.target")
machine.succeed("loginctl enable-linger alice")
machine.wait_until_succeeds("systemctl --user -M alice@ is-system-running | grep -E 'running|degraded'")
STATE = "/home/alice/.local/state/seele"
total = []

def ask(who="alice"):
    out = machine.succeed(f"su - {who} -c 'XDG_RUNTIME_DIR=/run/user/$(id -u) seele --json'")
    total.append(out)
    rep = json.loads(out)
    rep["state"] = {c["id"]: c["state"] for c in rep["checks"]}
    rep["titles"] = [f["title"] for f in rep["findings"]]
    print(rep["state"], rep["titles"], [c["text"] for c in rep["checks"]])
    return rep

def done():
    print(machine.succeed("su - alice -c 'seele done'"))
    time.sleep(1)

with subtest("the first hearing looks back 7 days and does not claim what it cannot know"):
    r = ask()
    assert r["first"] and abs(r["now"] - r["since"] - 7 * 86400) < 5
    assert r["state"]["disks"] == r["state"]["starts"] == "first" and not r["clear"]
    assert r["state"]["crashes"] == "clear", "a new computer has a complete journal"
with subtest("looking saves nothing"):
    # The first system contains its variants, so the comparison needs two separate ones.
    machine.succeed("ln -s $(realpath /run/current-system/specialisation) /root/variants; /root/variants/plain/bin/switch-to-configuration test")
    machine.succeed("su - alice -c seele")
    machine.fail(f"ls {STATE}")
with subtest("after 'done', everything is clear"):
    done()
    before = machine.succeed(f"cat {STATE}/last.json")
    r = ask()
    assert r["clear"] and not r["findings"], r
    assert "ALL CLEAR" in machine.succeed("su - alice -c seele")
    assert machine.succeed(f"cat {STATE}/last.json") == before
with subtest("planted causes appear, in the right order"):
    machine.execute("for i in 1 2 3; do su - alice -c 'crashy --password=GEHEIM' || true; done")
    machine.execute("systemctl start flaky || true; touch /tmp/better; systemctl start flaky; rm /tmp/better")
    machine.execute("systemctl --user -M alice@ start homeflaky || true; touch /tmp/better; systemctl --user -M alice@ start homeflaky")
    machine.fail("systemctl is-failed flaky")          # it recovered: the alarm of a desktop would not see it
    machine.succeed("dd if=/dev/zero of=/home/alice/big bs=1M count=1500 status=none; sync")
    machine.succeed("su - alice -c 'mkdir -p ~/.config/autostart; touch ~/.config/autostart/sneaky.desktop'")
    machine.succeed("nix-env -p /nix/var/nix/profiles/system --set /root/variants/more")
    machine.succeed("/nix/var/nix/profiles/system/bin/switch-to-configuration test")
    machine.wait_until_succeeds("journalctl MESSAGE_ID=fc2e22bc6ee647b6b90729ab34a250b1 -o cat | grep -c 'crashy.*dumped core' | grep -x 3", timeout=60)
    machine.succeed("journalctl -o json | grep -q GEHEIM")      # control: the journal does hold the secret
    r = ask()
    print(machine.succeed("su - alice -c seele"))
    for want in ("crashy crashed 3 times", "flaky failed once", "homeflaky failed once", "Disk / grew by 2 GB", "sneaky starts by itself now",
                 "newcomer starts by itself now", "The system changed once"):
        assert want in r["titles"], want
    who = [f["who"] for f in r["findings"]]
    assert who == sorted(who, key=["without you", "by you or a program", "by you"].index), who
    changed = next(f for f in r["findings"] if f["title"].startswith("The system"))
    assert changed["detail"] == "New: hello.", changed
    assert not r["clear"] and not any(c["text"] for c in r["checks"])
with subtest("a small file is no finding"):
    done()
    machine.succeed("dd if=/dev/zero of=/home/alice/small bs=1M count=300 status=none; sync")
    r = ask()
    assert r["clear"], r
with subtest("a journal that starts later is only partly clear"):
    machine.succeed("sed -i 's/\"time\": [0-9.]*/\"time\": '$(($(date +%s) - 3 * 86400))'/' " + STATE + "/last.json")
    machine.succeed("cp --remove-destination $(realpath /etc/machine-id) /tmp/mid; rm /etc/machine-id; cp /tmp/mid /etc/machine-id; touch -d '30 days ago' /etc/machine-id")
    machine.succeed("journalctl --rotate; journalctl --vacuum-time=1s; sleep 2")
    r = ask()
    assert r["state"]["crashes"] == r["state"]["services"] == "partly" and not r["clear"], r
with subtest("no right to read the journal is not 'nothing happened'"):
    machine.succeed("su - bob -c 'mkdir -p ~/.local/state/seele'")
    r = ask("bob")
    assert r["state"]["crashes"] == r["state"]["services"] == "unreadable" and not r["clear"], r
    assert "Not readable" in machine.succeed("su - bob -c seele")
with subtest("a damaged file gives a first hearing, not a crash"):
    machine.succeed(f"echo '{{ broken' > {STATE}/last.json")
    assert ask()["first"]
with subtest("a computer that does not record crashes says so"):
    machine.succeed("echo core > /proc/sys/kernel/core_pattern")
    assert ask()["state"]["crashes"] == "unreadable"
with subtest("program arguments never appear"):
    assert not any("GEHEIM" in t for t in total)
with subtest("wrong times are refused"):
    for bad in ("25:00", "soon", "2020-01-01 10:00"):
        machine.fail(f"su - alice -c 'seele at \"{bad}\" x'")
with subtest("the self-test of the guide works"):
    machine.succeed("echo '|/run/current-system/systemd/lib/systemd/systemd-coredump %P %u %g %s %t %c %h' > /proc/sys/kernel/core_pattern")
    me = lambda cmd: machine.succeed(f"su - alice -c 'export XDG_RUNTIME_DIR=/run/user/1000; {cmd}'")
    me("seele done"); assert "ALL CLEAR" in me("seele")
    me("systemd-run --user --unit=planted false"); time.sleep(1)
    out = me("seele"); assert "planted failed once" in out and "ALL CLEAR" not in out, out
    me("systemctl --user reset-failed planted"); assert "planted failed once" in me("seele")
with subtest("nothing is lost right after a hearing"):
    for i in range(12):
        out = machine.succeed(f"su - alice -c 'export XDG_RUNTIME_DIR=/run/user/1000; seele done >/dev/null; systemd-run --user -q --wait --collect --unit=quick{i} false || true; sleep 0.3; seele'")
        assert f"quick{i} failed once" in out, f"round {i}: {out}"
