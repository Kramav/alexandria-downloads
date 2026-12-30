# nerv-update: newest version, broken downloads, a good update, files changed by hand, a build that fails, a flake in Git.
start_all()
sign_in()
C = "/etc/nixos"
# An update replaces /etc, so the test files move out of it first.
machine.succeed("mkdir -p /root/src && cp -rL /etc/nerv-new /etc/nerv-manifest.py /etc/nerv-config.nix /root/src/; mkdir -p /root/src/seele; cp -rL /etc/seele-new /root/src/seele/seele; chmod -R u+w /root/src/seele")

def pack(name, change="true", manifest=True, seele=True):
    """Make a download like the public one, with one change inside nerv/."""
    d = f"/tmp/{name}"
    n = f"{d}/nerv-nixos/nerv-hyprland"
    machine.succeed(f"rm -rf {d}; mkdir -p {n}/tools {d}/nerv-nixos/nixos-kali-workstation/config")
    machine.succeed(f"cp -rL /root/src/nerv-new {n}/nerv; chmod -R u+w {n}/nerv; cp -L /root/src/nerv-manifest.py {n}/tools/manifest.py")
    machine.succeed(f"echo '{{ }} # kali {name}' > {d}/nerv-nixos/nixos-kali-workstation/config/kali.nix")
    if seele:
        machine.succeed(f"cp -rL /root/src/seele {d}/nerv-nixos/; echo '# {name}' >> {d}/nerv-nixos/seele/seele/seele.nix")
    machine.succeed(f"cd {n}/nerv && {change}")
    if manifest:
        machine.succeed(f"python3 {n}/tools/manifest.py")
    machine.succeed(f"tar czf /tmp/{name}.tar.gz -C {d} nerv-nixos; chmod 644 /tmp/{name}.tar.gz")

def update(name, args="", timeout=900):
    status, out = machine.execute(user(f"NERV_URL=file:///tmp/{name}.tar.gz nerv-update {args} 2>&1"), timeout=timeout)
    print(f"--- {name} {args}: exit {status}\n" + "\n".join(out.splitlines()[-12:]))
    return status, out

def files():
    return machine.succeed(f"cd {C} && find . -path ./.git -prune -o -type f -exec sha256sum {{}} + | sort -k2")

def clean():
    machine.fail(f"ls -d {C}.nerv-new")
    machine.fail("ls -d /tmp/tmp.*/new")

mark = "echo '-- marker {}' >> hypr/hyprland.lua"
with subtest("a normal configuration with an older NERV"):
    pack("v1")
    machine.succeed(f"mkdir -p {C}; cp -r /tmp/v1/nerv-nixos/nerv-hyprland/nerv {C}/nerv; cp -L /root/src/nerv-config.nix {C}/configuration.nix")
    machine.succeed(f"cp /tmp/v1/nerv-nixos/nixos-kali-workstation/config/kali.nix {C}/kali.nix")
    status, out = update("v1")
    assert status == 0 and "newest version" in out
with subtest("broken downloads change nothing"):
    before = files()
    machine.succeed("head -c 20000 /tmp/v1.tar.gz > /tmp/cut.tar.gz; echo hello > /tmp/text.tar.gz")
    pack("lost", "rm bin/nerv-ctl", manifest=False)
    for name in ("cut", "text", "lost", "missing"):
        status, out = update(name)
        assert status == 1 and "Nothing was changed" in out, out
    assert files() == before; clean()
with subtest("a build that fails changes nothing"):
    pack("bad", "echo 'this is not Nix {' >> nerv.nix")
    system = machine.succeed("readlink /run/current-system")
    status, out = update("bad")
    assert status == 1 and "The build failed" in out, out
    assert files() == before and machine.succeed("readlink /run/current-system") == system; clean()
with subtest("a good update"):
    pack("v2", mark.format("two") + "; sed -i 's/Settings: limits and times/NEW KEY/' hypr/hyprland.lua")
    assert "There is an update" in update("v2", "--check")[1]
    config = machine.succeed(f"sha256sum {C}/configuration.nix")
    wall = machine.succeed("systemctl --user -M alice@ show -P MainPID nerv-wall")
    status, out = update("v2")
    assert status == 0, out
    machine.succeed("grep -q 'marker two' /etc/nerv/hypr/hyprland.lua")
    machine.succeed("grep -q '#ff5511' /etc/nerv/themes/orange.json && grep -q '#ff5511' /etc/nerv/look/orange/kitty.conf")
    machine.succeed(f"grep -q 'kali v2' {C}/kali.nix; ls /home/alice/.local/state/nerv/backup/nerv/nerv.nix")
    assert machine.succeed(f"sha256sum {C}/configuration.nix") == config
    desktop_ready()
    assert machine.succeed("systemctl --user -M alice@ show -P MainPID nerv-wall") != wall, "the wall still shows the old files"
    machine.succeed(user("hyprctl binds -j | grep -q 'NEW KEY'"))      # the keys are new too, without a new login
    machine.screenshot("after-update"); clean()
    machine.fail(f"ls {C}/seele")            # never added by itself
    assert "No program changed" in out or "Changed programs" in out, out
    assert "newest version" in update("v2")[1]
with subtest("files changed by hand are found, and --force replaces them"):
    pack("v3", mark.format("three"))
    machine.succeed(f"echo '-- mine' >> {C}/nerv/hypr/hyprland.lua")
    before = files()
    status, out = update("v3")
    assert status == 1 and "hypr/hyprland.lua" in out and files() == before, out
    assert update("v3", "--force")[0] == 0
    machine.succeed("grep -q 'marker three' /etc/nerv/hypr/hyprland.lua; grep -q -- '-- mine' /home/alice/.local/state/nerv/backup/nerv/hypr/hyprland.lua")
with subtest("SEELE is renewed when you have it, and the end names what changed"):
    machine.succeed(f"cp -r /tmp/v3/nerv-nixos/seele/seele {C}/seele; rm -r {C}/seele/shell {C}/seele/font; sed -i 's|./nerv/nerv.nix|./nerv/nerv.nix ./seele/seele.nix|; s|nerv = {{|seele.enable = true; nerv = {{|' {C}/configuration.nix")
    pack("s1")
    machine.succeed("cp -r /tmp/v3/nerv-nixos/nerv-hyprland/nerv/. /tmp/s1/nerv-nixos/nerv-hyprland/nerv/; tar czf /tmp/s1.tar.gz -C /tmp/s1 nerv-nixos")
    status, out = update("s1")                    # only seele/ and kali.nix are different
    assert status == 0 and "Changed programs" in out and "  seele: " in out, out
    listed = out.split("Changed programs")[1]
    assert "unit-" not in listed and "etc-" not in listed and not re.search(r"^  [0-9a-z]{32}", listed, re.M), listed
    machine.succeed(f"tail -n 1 {C}/seele/seele.nix | grep -q s1; tail -n 1 /home/alice/.local/state/nerv/backup/seele/seele.nix | grep -q v3; ls /etc/nerv-add/seele.lua")
    # The old folder had no pages and no font. The update brings them, and the key works without a new login.
    machine.succeed(f"ls {C}/seele/shell/call.qml {C}/seele/font/Archivo.ttf /etc/seele/shell/call.qml")
    machine.send_key("meta_l-s"); machine.wait_until_succeeds(user("quickshell ipc -p /etc/seele/shell/call.qml call seele state") + " | grep -q read", timeout=60)
    machine.sleep(1); machine.screenshot("seele-after-update"); machine.send_key("esc")
    pack("sbad"); machine.succeed("echo 'not Nix {' >> /tmp/sbad/nerv-nixos/seele/seele/seele.nix; tar czf /tmp/sbad.tar.gz -C /tmp/sbad nerv-nixos")
    before = files()
    assert update("sbad", "--force")[0] == 1 and files() == before
    pack("old", seele=False)                       # a download without SEELE leaves yours alone
    assert update("old", "--force")[0] == 0
    machine.succeed(f"tail -n 1 {C}/seele/seele.nix | grep -q s1")
def add(nix):
    """A change that puts one more line into the settings of nerv.nix."""
    return f"python3 -c {shlex.quote(f'p="nerv.nix"; s=open(p).read(); a="  config = mkIf cfg.enable {{"; assert s.count(a) == 1; open(p, "w").write(s.replace(a, a + {nix!r}))')}"

with subtest("a switch that fails goes back to the old system"):
    pack("noboot", add(' system.build.installBootLoader = lib.mkForce "/run/current-system/sw/bin/false";'))
    before = files()
    links = "readlink -f /run/current-system /nix/var/nix/profiles/system"
    system = machine.succeed(links)
    status, out = update("noboot")
    assert status == 1 and "The switch failed" in out, out
    assert files() == before and machine.succeed(links) == system; clean()
with subtest("one service that does not start does not undo an update"):
    pack("service", add(' systemd.services.broken = { wantedBy = [ "multi-user.target" ]; serviceConfig = { Type = "oneshot"; ExecStart = "/run/current-system/sw/bin/false"; }; };'))
    status, out = update("service")
    assert status == 0 and "a service reported a problem" in out, out
    machine.succeed(f"grep -q services.broken {C}/nerv/nerv.nix"); clean()
with subtest("a flake in Git gets new files too"):
    path = machine.succeed("nix-instantiate --eval --raw -E '<nixpkgs>+\"\"'").strip()
    flake = '{ inputs.nixpkgs.url = "path:%s"; outputs = { nixpkgs, ... }: { nixosConfigurations.machine = nixpkgs.lib.nixosSystem { modules = [ ./configuration.nix ]; }; }; }' % path
    machine.succeed("mkdir -p /root/.config/nix; echo 'experimental-features = nix-command flakes' > /root/.config/nix/nix.conf")
    machine.succeed(f"cat > {C}/flake.nix <<'E'\n{flake}\nE\ncd {C} && git init -q && git add -A && git -c user.name=t -c user.email=t@t commit -qm x")
    machine.succeed("systemctl reset-failed || true")
    pack("v4", "echo hello > hypr/new-file.lua")
    status, out = update("v4")
    assert status == 0, out
    machine.succeed("ls /etc/nerv/hypr/new-file.lua"); clean()
