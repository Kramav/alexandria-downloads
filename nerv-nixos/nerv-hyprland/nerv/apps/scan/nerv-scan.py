"""Starts nmap and says what it finds, one line of JSON for each step. It keeps the results of a scan, so that the next one can say what is new.

nerv-scan plan DEPTH TARGET    the commands that would run, and how many addresses they ask
nerv-scan run DEPTH TARGET     DEPTH: who, quick, programs, all, or own (TARGET is then your own nmap command)
nerv-scan home                 your own network, and the scans before
nerv-scan forget               delete all kept results
Results: ~/.local/state/nerv/scan, readable only for you. At most 60 are kept.
"""
import glob
import ipaddress
import json
import os
import re
import shlex
import shutil
import signal
import socket
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

KEEP = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "nerv", "scan")
DEPTH = {"who": ["-sn"], "quick": ["-F", "-T4"], "programs": ["-sV", "-T4"], "all": ["-p-", "-sV", "-O", "-T4"]}
# Doors that send everything readable, or let in anyone who asks, unless somebody changed that. {port: (name, what it means, what you can do)}
# With administrator rights, this program cannot stop nmap itself. So nmap hangs on a line to us: when we end, for any reason, the line ends and nmap stops.
LEASH = 'exec 3<&0; "$@" </dev/null & n=$!; { read -r _ <&3; kill $n; } & wait $n'
RISK = {
    21: ("FTP", "It sends the password and the files as readable text.", "Use sftp, which comes with ssh, and turn FTP off."),
    23: ("TELNET", "It sends every letter as readable text, also the password.", "Turn telnet off on the device and use ssh."),
    512: ("REXEC", "It takes commands and sends the password as readable text.", "Turn it off and use ssh."),
    513: ("RLOGIN", "It trusts other computers by their name.", "Turn it off and use ssh."),
    514: ("RSH", "It takes commands from computers that it trusts by name.", "Turn it off and use ssh."),
    2375: ("DOCKER", "Without a lock, anyone who reaches it can become administrator there.", "Close it, or use port 2376 with certificates."),
    5555: ("ANDROID DEBUG", "It can give another computer control over the device.", "Turn off wireless debugging in the settings of the device."),
    6379: ("REDIS", "Many of these databases ask for no password.", "Let it listen on 127.0.0.1 only, and set a password."),
    9200: ("ELASTICSEARCH", "Older versions ask for no password.", "Let it listen on 127.0.0.1 only, or turn on its security."),
    11211: ("MEMCACHED", "It normally asks for no password.", "Let it listen on 127.0.0.1 only."),
    27017: ("MONGODB", "It asks for no password until somebody sets that up.", "Let it listen on 127.0.0.1 only, and turn on its access control."),
}


def say(**row):
    print(json.dumps(row), flush=True)


def stop(text):
    say(e="fail", text=text)
    sys.exit(1)


def sh(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=10).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def table(*cmd):
    try:
        return json.loads(sh(*cmd) or "[]")
    except ValueError:
        return []


def home():
    """The network of the first way out, at most 256 addresses of it, the addresses of this computer, and the router."""
    way = next((r for r in table("ip", "-j", "-4", "route", "show", "default")), {})
    mine, net = [], ""
    for link in table("ip", "-j", "-4", "addr"):
        for a in link.get("addr_info", []):
            mine.append(a["local"])
            if link.get("ifname") == way.get("dev") and not net:
                net = str(ipaddress.ip_network(f"{a['local']}/{max(24, a['prefixlen'])}", strict=False))
    return net, mine, way.get("gateway", "")


def size(target):
    """How many addresses. None: a name, or a form that only nmap reads."""
    try:
        return ipaddress.ip_network(target, strict=False).num_addresses
    except ValueError:
        return None


def words(target):
    out = target.split()
    if not out:
        stop("Write an address, a name or a network first.")
    for w in out:
        if not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.:,*/-]*", w):
            stop(f"This is not an address: {w}")
    return out


def commands(depth, target):
    """The nmap commands. A network takes two steps: first who is there, then the doors of those who are."""
    if depth == "own":
        try:
            own = shlex.split(target)
        except ValueError:
            stop("A quotation mark is missing.")
        root = own[:1] == ["sudo"]
        own = own[1:] if root else own
        own = own[1:] if own[:1] == ["nmap"] else own
        if not own:
            stop("Write the options and the address of your nmap command.")
        if any(re.match(r"-o[NXSGA]|--resume|--stylesheet|--webxml", w) for w in own):
            stop("Leave out -o. This window keeps the result itself.")
        return [own], root
    if depth not in DEPTH:
        stop("Unknown depth.")
    to = words(target)
    many = len(to) > 1 or (size(to[0]) or (1 if re.fullmatch(r"[A-Za-z0-9_.-]*[A-Za-z][A-Za-z0-9_.-]*", to[0]) else 2)) > 1
    if depth == "who":
        return [["-sn", *to]], False
    six = ["-6"] if ":" in to[0] else []
    if many:
        return [["-sn", *six, *to], [*DEPTH[depth], "-Pn", *six, "FOUND"]], depth == "all"
    return [[*DEPTH[depth], *six, *to]], depth == "all"


def text_of(cmds, root):
    sudo = "sudo " if root else ""
    return [(sudo if "-O" in c or len(cmds) == 1 else "") + "nmap " + shlex.join(c).replace("FOUND", "(the devices found)") for c in cmds]


def vendors():
    """The makers of network cards, from the list that comes with nmap: {first six digits: maker}."""
    exe = shutil.which("nmap")
    path = exe and os.path.join(os.path.dirname(os.path.dirname(os.path.realpath(exe))), "share/nmap/nmap-mac-prefixes")
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return dict(line.rstrip("\n").split(" ", 1) for line in f if " " in line and line[0] != "#")
    except (OSError, TypeError, ValueError):
        return {}


def neighbors():
    """The devices that answered this computer lately, as Linux knows them: {address: hardware address}. Needs no password."""
    return {r["dst"]: r["lladdr"].upper() for r in table("ip", "-j", "neigh") if r.get("lladdr") and not {"FAILED", "INCOMPLETE"} & set(r.get("state", []))}


def host_of(x):
    """One device from the answer of nmap."""
    if x.find("status") is None or x.find("status").get("state") != "up":
        return None
    h = {"ip": "", "name": "", "mac": "", "maker": "", "wait": None, "ports": [], "closed": 0, "silent": 0, "system": "", "why": x.find("status").get("reason", "")}
    for a in x.findall("address"):
        if a.get("addrtype") == "mac":
            h["mac"], h["maker"] = a.get("addr", ""), a.get("vendor", "")
        else:
            h["ip"] = a.get("addr", "")
    names = x.findall("hostnames/hostname")
    h["name"] = names[0].get("name", "") if names else ""
    t = x.find("times")
    if t is not None and (t.get("srtt") or "").isdigit():
        h["wait"] = int(t.get("srtt")) / 1000
    for p in x.findall("ports/port"):
        state = p.find("state").get("state", "")
        s = p.find("service")
        s = {} if s is None else s.attrib
        if state != "open":
            h["closed" if state == "closed" else "silent"] += 1
            continue
        n = int(p.get("portid"))
        program = " ".join(v for v in (s.get("product"), s.get("version"), s.get("extrainfo") and f"({s['extrainfo']})") if v)
        h["ports"].append({"n": n, "way": p.get("protocol", "tcp"), "what": s.get("name", ""), "lock": s.get("tunnel") == "ssl", "program": program, "sure": s.get("method") == "probed"})
    for e in x.findall("ports/extraports"):
        h["closed" if e.get("state") == "closed" else "silent"] += int(e.get("count", 0))
    best = x.find("os/osmatch")
    if best is not None:
        h["system"] = f"{best.get('name')}, {best.get('accuracy')}% sure"
    return h


def covered(spec):
    """The ports that a scan asked, from its own list "1-3,80"."""
    out = set()
    for part in (spec or "").split(","):
        a, _, b = part.partition("-")
        if a.isdigit():
            out.update(range(int(a), int(b or a) + 1))
    return out


def kept():
    out = []
    for path in sorted(glob.glob(KEEP + "/*.json"), reverse=True):
        try:
            with open(path, encoding="utf-8") as f:
                out.append(json.load(f))
        except (OSError, ValueError):
            pass
    return out


def compare(hosts, asked, before):
    """Marks what is new since the scan before. A door counts as new only if the scan before asked for it too."""
    old = {h["ip"]: h for h in before["hosts"]} if before else {}
    seen = covered(before.get("asked")) if before else set()
    for h in hosts:
        o = old.get(h["ip"])
        h["new"] = bool(before) and o is None
        was = {(p["n"], p["way"]) for p in o["ports"]} if o else set()
        now = {(p["n"], p["way"]) for p in h["ports"]}
        for p in h["ports"]:
            p["new"] = bool(o) and p["way"] == "tcp" and p["n"] in seen and (p["n"], p["way"]) not in was
        h["gone"] = sorted(n for n, w in was - now if w == "tcp" and n in covered(asked)) if o else []


def risk(h):
    for p in h["ports"]:
        r = RISK.get(p["n"]) if p["way"] == "tcp" and not p["lock"] else None
        if r and p["sure"] and p["what"] in ("http", "https", "ssh"):
            r = None                      # another program stands behind this number
        p["risk"] = {"name": r[0], "why": r[1], "do": r[2]} if r else None


def run(depth, target):
    if not shutil.which("nmap"):
        stop("nmap is not installed.")
    cmds, root = commands(depth, target)
    lines = text_of(cmds, root)
    same = [k for k in kept() if k["target"] == target and k["depth"] != "own"]
    before = next((k for k in same if depth == "who" or k["asked"]), same[0] if same else None)
    say(e="start", commands=lines, before=before["time"] if before else 0)
    makers, (_, mine, router) = vendors(), home()
    hosts, asked, began = {}, "", time.time()

    def show(h, done):
        h["me"], h["router"] = h["ip"] in mine, h["ip"] == router
        if h["mac"] and not h["maker"]:
            h["maker"] = makers.get(h["mac"].replace(":", "")[:6], "")
        old = hosts.get(h["ip"])
        for k in ("name", "mac", "maker", "wait"):
            h[k] = h[k] or (old and old[k]) or h[k]
        h["done"] = done
        hosts[h["ip"]] = h
        risk(h)
        compare([h], asked, before)
        say(e="host", host=h)

    for i, cmd in enumerate(cmds):
        last = i == len(cmds) - 1
        if "FOUND" in cmd:
            found = [ip for ip in hosts if (":" in ip) == ("-6" in cmd)]
            if not found:
                break
            cmd = cmd[:-1] + found
        full = ["nmap", "--noninteractive", "--stats-every", "1s", "-oX", "-", *cmd]
        if root and (last or len(cmds) == 1):
            say(e="task", text="WAITS FOR YOUR PASSWORD")
            full = ["run0", "--pipe", f"--unit=nmap-scan-{os.getpid()}", "--background=", "--description=nmap, started by the window Scan", shutil.which("bash"), "-c", LEASH, "nmap", os.path.realpath(shutil.which("nmap")), *full[1:]]
        p = subprocess.Popen(full, stdout=subprocess.PIPE, stderr=subprocess.PIPE, stdin=subprocess.PIPE if root else subprocess.DEVNULL, env={**os.environ, "SYSTEMD_BUS_TIMEOUT": "10min"})      # time to type the password
        signal.signal(signal.SIGTERM, lambda *_: (p.terminate(), sys.exit(143)))
        pull, ended, heard = ET.XMLPullParser(["start", "end"]), False, False
        try:
            while data := os.read(p.stdout.fileno(), 65536):
                heard = True; pull.feed(data)
                for kind, x in pull.read_events():
                    if kind == "start" and x.tag == "scaninfo" and x.get("protocol") == "tcp":
                        asked = x.get("services", "")
                    elif kind == "start" and x.tag == "taskbegin":
                        say(e="task", text=x.get("task", "").upper(), step=i + 1, of=len(cmds))
                    elif kind == "start" and x.tag == "taskprogress":
                        left = float(x.get("etc", 0)) - time.time()
                        say(e="part", part=min(1, float(x.get("percent", 0)) / 100), left=max(0, round(left)), step=i + 1, of=len(cmds))
                    elif kind == "end" and x.tag == "host":
                        h = host_of(x)
                        if h:
                            show(h, last)
                        x.clear()
                    elif kind == "end" and x.tag == "finished":
                        ended = x.get("exit", "success") == "success"
        except ET.ParseError:
            pass
        err = p.stderr.read().decode(errors="replace").strip().splitlines()
        code = p.wait()
        if code or not ended:
            if root and not heard and (not err or re.search(r"(?i)denied|authenti|not authorized|not permitted|timed out", " ".join(err))):
                stop("No password, no scan. Nothing was sent.")
            stop((err or ["nmap stopped before the end."])[-1][:200])
        if cmd[0] == "-sn":               # devices that ignore nmap still tell Linux their hardware address
            spaces = []
            for w in target.split():
                try:
                    spaces.append(ipaddress.ip_network(w, strict=False))
                except ValueError:
                    pass
            for ip, mac in neighbors().items():
                a = ipaddress.ip_address(ip)
                if any(a.version == s.version and a in s for s in spaces):
                    if ip in hosts:
                        show({**hosts[ip], "mac": mac}, last)
                    else:
                        show({"ip": ip, "name": "", "mac": mac, "maker": "", "wait": None, "ports": [], "closed": 0, "silent": 0, "system": "", "why": "arp"}, last)
    rows = list(hosts.values())
    for h in rows:
        h["done"] = True
    lost = [h["name"] or h["ip"] for h in (before["hosts"] if before else []) if h["ip"] not in hosts]
    result = {"time": int(began), "took": round(time.time() - began), "target": target, "depth": depth, "commands": lines, "asked": asked, "hosts": rows}
    os.makedirs(KEEP, mode=0o700, exist_ok=True)
    path = os.path.join(KEEP, time.strftime("%Y%m%d-%H%M%S", time.localtime(began)) + ".json")
    with open(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as f:
        json.dump(result, f)
    for old in sorted(glob.glob(KEEP + "/*.json"), reverse=True)[60:]:
        os.remove(old)
    say(e="done", took=result["took"], lost=lost)


def main():
    a = sys.argv[1:]
    if a[:1] == ["run"] and len(a) == 3:
        run(a[1], a[2].strip())
    elif a[:1] == ["plan"] and len(a) == 3:
        cmds, root = commands(a[1], a[2].strip())
        n = [size(w) for w in a[2].split()] if a[1] != "own" else [None]
        say(e="plan", commands=text_of(cmds, root), root=root, addresses=sum(n) if all(n) else None)
    elif a == ["home"]:
        net, mine, router = home()
        rows = [{k: s[k] for k in ("time", "target", "depth")} | {"devices": len(s["hosts"])} for s in kept()]
        name = socket.gethostname()
        say(e="home", net=net, mine=mine, router=router, name=name, before=rows[:8], ready=bool(shutil.which("nmap")))
    elif a[:1] == ["show"] and len(a) == 2 and a[1].isdigit():
        s = next((k for k in kept() if k["time"] == int(a[1])), None)
        say(e="kept", scan=s) if s else stop("This result is gone.")
    elif a == ["forget"]:
        for path in glob.glob(KEEP + "/*.json"):
            os.remove(path)
        print("All kept results are deleted.")
    else:
        print(__doc__)
        sys.exit(2)


main()
