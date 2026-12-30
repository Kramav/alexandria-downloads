# The colors of the programs in nerv-essentials.nix: does each one start with them, does your own setting win, and pictures of all.
start_all(); sign_in()
wrong = []
def check(what, good, seen=""):
    print(("PASS " if good else "FAIL ") + what + f": {str(seen)[:300]}")
    if not good: wrong.append(what)
hypr = lambda x: machine.succeed(user("hyprctl dispatch " + shlex.quote(x)))
run = lambda c: hypr(f"hl.dsp.exec_cmd([[{c}]])")
ok = lambda c: machine.succeed(user(c) + " 2>&1").strip()
W = "/home/alice/work"
def term(name, command, wait=3): machine.succeed(f"printf '%s\\n' '#!/bin/sh' {shlex.quote('cd ' + W)} {shlex.quote(command)} > /tmp/{name}.sh; chmod +x /tmp/{name}.sh"); run(f"kitty --hold /tmp/{name}.sh"); machine.sleep(wait)
def clear():
    for x in json.loads(machine.succeed(user("hyprctl -j clients"))): machine.execute(f"kill {x['pid']}")
    machine.sleep(3)

ok("""mkdir -p ~/work && cd ~/work && git init -q . && git config user.email a@b.c && git config user.name Alice && printf 'import os\\n\\n# yellow from here\\nLIMIT = 75\\n\\ndef color(use: int) -> str:\\n    if use > LIMIT:\\n        return "yellow"\\n    return os.environ.get("CALM", "green")\\n\\nclass Block:\\n    name = "MAGI"\\n    ready = True\\n' > wall.py && printf '#!/bin/sh\\ncd $1\\nrm -rf $2/*\\necho `date`\\n' > clean.sh && printf 'line one\\nyellow = 80\\nline three\\n' > notes.txt && git add . && git commit -qm 'the first wall' && git tag v1 && sed -i s/75/80/ wall.py && printf 'github = "GITHUB_BAIT"\\n' > keys.py && printf 'rules:\\n- id: remove-all\\n  languages: [bash]\\n  severity: ERROR\\n  message: This removes a whole folder.\\n  pattern: rm -rf $X\\n' > rule.yml""")
# A made-up key as bait for gitleaks. It is put together here, so that no file of ours looks as if it held one.
machine.succeed("sed -i s/GITHUB_BAIT/" + "ghp" + "_" + "1234567890abcdefghijABCDEFGHIJ123456" + "/ /home/alice/work/keys.py")
link = lambda p: machine.succeed(f"readlink -f /home/alice/{p}; test -s /home/alice/{p}").strip()
for p in (".config/micro/colorschemes/nerv.micro", ".claude/themes/nerv.json", ".codex/themes/nerv.tmTheme"): check(f"the link {p}", "/look/orange" in link(p), link(p))
json.loads(machine.succeed("cat /home/alice/.claude/themes/nerv.json")); check("the theme of Claude Code is whole", "@" not in machine.succeed("cat /home/alice/.claude/themes/nerv.json"))
import plistlib; check("the theme of Codex is whole", len(plistlib.loads(machine.succeed("cat /home/alice/.codex/themes/nerv.tmTheme").encode())["settings"]) > 15)
check("KeePassXC got its settings file", "classic" in machine.succeed("cat /home/alice/.config/keepassxc/keepassxc.ini"))

# 1: editor, history, scripts
term("micro", "exec micro wall.py"); term("git", "git -c core.pager=cat log --oneline --decorate -3; git status; git -c core.pager=cat diff"); term("shellcheck", "shellcheck clean.sh"); term("python", "python3 -i -c 'x = 80'")
machine.sleep(2); machine.screenshot("styles-1"); clear()
# 2: survey
term("gitleaks", "gitleaks dir . -v --redact"); term("semgrep", "semgrep scan --config rule.yml .", 9); term("lynis", "lynis audit system --quick 2>/dev/null | head -60", 9); term("nmap", "nmap -sT -p 1-1000 127.0.0.1")
check("gitleaks finds the bait", "leaks found" in machine.execute("cd /home/alice/work && gitleaks dir . --redact 2>&1")[1])
machine.sleep(2); machine.screenshot("styles-2"); clear()
# 3: mitmproxy with real requests
machine.succeed("systemd-run -u site --working-directory=/home/alice/work -p User=alice /run/current-system/sw/bin/python3 -m http.server 8000")
term("mitm", "exec mitmproxy -p 8080", 6); term("mitm2", "exec mitmproxy -p 8081", 3)
for p in ("8080", "8081"): machine.execute(user(f"for a in wall.py nothing.html '?q=magi&n=3' notes.txt; do curl -s -x http://127.0.0.1:{p} \"http://localhost:8000/$a\" >/dev/null; done; curl -s -X POST -d a=1 -x http://127.0.0.1:{p} http://localhost:8000/; true"))
machine.sleep(2); machine.send_key("ret"); machine.sleep(2); machine.screenshot("styles-3"); clear()
# 4: Wireshark
machine.succeed(user("sh -c 'dumpcap -q -i lo -a duration:5 -w /tmp/net.pcapng & sleep 1; ping -c 3 127.0.0.1; curl -s http://127.0.0.1:8000/; curl -s http://127.0.0.1:9; dig +tries=1 +timeout=1 @127.0.0.1 nerv.test || getent hosts nerv.test; wait' >/dev/null 2>&1; true"))
run("wireshark /tmp/net.pcapng"); machine.sleep(12); machine.screenshot("styles-4")
check("Wireshark reads our folder", "nerv-wireshark-data" in ok("tshark -G folders"), ok("tshark -G folders | grep Global | head -1")); check("and finds the colors", "ffb000" in ok("tshark -G currentprefs | grep stream.client.fg"), ok("tshark -G currentprefs | grep stream.client.fg"))
rules = ok("tshark --color -r /tmp/net.pcapng 2>&1 | head -3"); check("the rules of the packets have no fault", "color" not in rules.lower() or "\x1b" in rules, repr(rules[:200])); clear()
# 5: safe and virtual machines
ok("""printf 'tokyo3\\ntokyo3\\n' | keepassxc-cli db-create -p ~/safe.kdbx; for n in Mail Bank Server; do echo tokyo3 | keepassxc-cli add -q -u alice -g ~/safe.kdbx $n; done; true""")
run("virt-manager"); machine.sleep(5); run("keepassxc /home/alice/safe.kdbx"); machine.sleep(9); machine.send_chars("tokyo3\n"); machine.sleep(6); machine.screenshot("styles-5"); clear()
run("zenmap -t 127.0.0.1 -n"); machine.sleep(6); machine.send_key("ret"); machine.sleep(12); machine.screenshot("styles-z1")
machine.succeed("runuser -u alice -- nmap -sT -p 1-9000 -oX /tmp/scan.xml 127.0.0.1"); clear(); run("zenmap -f /tmp/scan.xml"); machine.sleep(5); machine.send_key("ret"); machine.sleep(6); machine.screenshot("styles-z2"); clear()
term("gemini", "export GEMINI_API_KEY=x; exec gemini", 12)
check("gemini takes both settings files", "Skipping system" not in machine.succeed("su - alice -c 'cd work; GEMINI_API_KEY=x timeout 25 gemini --skip-trust -p hello 2>&1 || true'")); machine.screenshot("styles-g"); clear()
# 6: the two AI helpers, against pretend providers
machine.succeed("systemd-run -u ai /run/current-system/sw/bin/pretend-ai")
ok("""mkdir -p ~/.codex; printf 'model = "gpt-5.5"\\nmodel_provider = "t"\\n[projects."/home/alice/work"]\\ntrust_level = "trusted"\\n[model_providers.t]\\nname = "t"\\nbase_url = "http://127.0.0.1:9002/v1"\\nenv_key = "K"\\nwire_api = "responses"\\n' > ~/.codex/config.toml; echo '{"theme":"custom:nerv","hasCompletedOnboarding":true,"projects":{"/home/alice/work":{"hasTrustDialogAccepted":true}}}' > ~/.claude.json""")
env = "export ANTHROPIC_BASE_URL=http://127.0.0.1:9002 CLAUDE_CODE_OAUTH_TOKEN=k CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 K=x; exec "
term("claude", env + "claude", 9); machine.send_chars("fix it"); machine.sleep(1); machine.send_key("ret"); machine.sleep(6)
term("codex", env + "codex", 8); machine.screenshot("styles-6a"); machine.send_key("f2"); machine.sleep(2); machine.screenshot("styles-6b"); machine.send_key("esc"); machine.sleep(1); machine.send_chars("fix it"); machine.sleep(1); machine.send_key("ret"); machine.sleep(6); machine.screenshot("styles-6"); machine.send_key("f2"); machine.sleep(2); machine.screenshot("styles-6c")
check("Codex did not look for a new version", machine.execute("ls /home/alice/.codex/version.json")[0] != 0, machine.succeed("ls -A /home/alice/.codex; cat /etc/codex/config.toml"))
machine.succeed(user("nerv-ctl look amber")); machine.sleep(4); machine.screenshot("styles-7"); clear()
term("micro", "exec micro wall.py"); term("mitm", "exec mitmproxy -p 8082", 5); run("wireshark /tmp/net.pcapng"); machine.sleep(9); machine.screenshot("styles-8")
check("micro has the colors", "nerv" in machine.succeed("tr '\\0' ' ' < /proc/$(pgrep -u alice -f '[-]colorscheme' | head -1)/cmdline"))
clear(); ok("""echo '{"colorscheme": "simple"}' > ~/.config/micro/settings.json; mkdir -p ~/.mitmproxy; echo 'console_palette: light' > ~/.mitmproxy/config.yaml"""); term("micro", "exec micro wall.py"); check("your own scheme for micro wins", machine.execute("pgrep -u alice -f '[-]colorscheme'")[0] != 0)
term("mitm", "exec mitmproxy -p 8083", 5); check("your own palette for mitmproxy starts", machine.execute("pgrep -u alice -f 'mitmproxy -p 8083'")[0] == 0); machine.screenshot("styles-9")
print("WRONG:", wrong if wrong else "nothing"); assert not wrong, wrong
