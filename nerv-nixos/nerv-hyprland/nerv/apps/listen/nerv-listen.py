"""Listens to the network with the programs of Wireshark, and says in plain words what it hears.

nerv-listen serve          the partner of the window: orders come in as lines of JSON, answers go out the same way
nerv-listen check FILTER   is this a filter that Wireshark knows?
The record lies in memory ($XDG_RUNTIME_DIR/nerv-listen), at most 100 MB, the oldest part goes first. It is gone when the window forgets it, or at sign-out.
"""
import functools
import glob
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET

HERE = os.environ.get("NERV_LISTEN") or os.path.dirname(os.path.realpath(__file__))
ROOM = os.path.join(os.environ.get("XDG_RUNTIME_DIR") or "/tmp", "nerv-listen")
# "SSL" alone is the word of tshark for a piece that it did not recognize, so it is not in this list.
LOCKED = re.compile(r"^(TLSv?[\d.]*|QUIC|SSHv?\d*|WireGuard|DTLSv?[\d.]*|ESP|OpenVPN)$")
# Traffic without a lock: {kind: (what others can read, what you can do)}
OPEN = {
    "HTTP": ("Everything on these pages can be read on the way.", "Open the address with https:// in front."),
    "IPP": ("Your page goes to the printer as readable data.", "Choose the address that begins with ipps:// in the printer settings."),
    "FTP": ("The password and the files go as readable text.", "Use sftp, which comes with ssh."),
    "FTP-DATA": ("The files go as readable data.", "Use sftp, which comes with ssh."),
    "TELNET": ("Every letter goes as readable text, also the password.", "Turn telnet off there and use ssh."),
    "SMTP": ("Mail goes as readable text.", "Turn on TLS for this server in your mail program."),
    "POP": ("Mail and password go as readable text.", "Turn on TLS for this server in your mail program."),
    "IMAP": ("Mail and password go as readable text.", "Turn on TLS for this server in your mail program."),
    "MQTT": ("The messages of a device go as readable text.", "Set up TLS on that server, port 8883."),
    "SNMP": ("The state of a device goes as readable text.", "Use version 3 of SNMP on the device, or turn it off."),
    "TFTP": ("Files go as readable data.", "Use sftp, which comes with ssh."),
    "RTSP": ("The orders for a camera or a player go as readable text.", "Look for a setting named RTSPS or TLS on the device."),
    "SIP": ("Who calls whom goes as readable text.", "Turn on TLS for SIP in the phone program."),
    "RSH": ("Commands go as readable text.", "Use ssh."),
}
# Small talk of the network. It is readable too, but it says only names and times.
SMALL = {"DNS": ("The names that you look up can be read.", "Turn on DNS over HTTPS in your browser, or DNS over TLS on this computer."), "MDNS": 0, "LLMNR": 0, "NBNS": 0, "SSDP": 0, "DHCP": 0, "DHCPv6": 0, "NTP": 0, "ICMP": 0, "ICMPv6": 0, "ARP": 0, "IGMPv2": 0, "IGMPv3": 0}
FIELDS = """frame.number frame.time_epoch frame.len _ws.col.protocol ip.src ip.dst ipv6.src ipv6.dst arp.src.proto_ipv4 arp.dst.proto_ipv4 arp.opcode
 tcp.srcport tcp.dstport udp.srcport udp.dstport tcp.flags.syn tcp.flags.ack tcp.flags.fin tcp.flags.reset tcp.len tcp.analysis.retransmission tcp.analysis.duplicate_ack
 tls.handshake.type tls.handshake.extensions_server_name http.request.method http.request.uri http.host http.response.code http.response.phrase
 dns.flags.response dns.flags.rcode dns.qry.name dns.a dns.aaaa icmp.type _ws.col.info""".split()
OUTPUT = ["-n", "-T", "fields", "-E", "separator=/t", "-E", "occurrence=a", "-E", "aggregator=,"] + [w for f in FIELDS for w in ("-e", f)]
gate = threading.Lock()


def say(**row):
    with gate:
        print(json.dumps(row), flush=True)


def sh(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, errors="replace", timeout=60).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def table(*cmd):
    try:
        return json.loads(sh(*cmd) or "[]")
    except ValueError:
        return []


def yes(v):
    return v[:1] in ("1", "T")


def row_of(line):
    v = dict(zip(FIELDS, line.rstrip("\n").split("\t")))
    if len(v) < len(FIELDS):
        return None
    one = lambda *names: next((v[n].split(",")[0] for n in names if v[n]), "")
    flags = "".join(c for c, n in (("S", "syn"), ("A", "ack"), ("F", "fin"), ("R", "reset")) if yes(v["tcp.flags." + n]))
    return {
        "n": int(v["frame.number"] or 0), "t": float(v["frame.time_epoch"] or 0), "size": int(v["frame.len"] or 0), "kind": v["_ws.col.protocol"],
        "from": one("ip.src", "ipv6.src", "arp.src.proto_ipv4"), "to": one("ip.dst", "ipv6.dst", "arp.dst.proto_ipv4"),
        "way": "tcp" if v["tcp.srcport"] else "udp" if v["udp.srcport"] else "", "p1": int(one("tcp.srcport", "udp.srcport") or 0), "p2": int(one("tcp.dstport", "udp.dstport") or 0),
        "flags": flags, "len": int(one("tcp.len") or 0), "again": bool(v["tcp.analysis.retransmission"]), "dup": bool(v["tcp.analysis.duplicate_ack"]),
        "hello": v["tls.handshake.type"].split(","), "site": one("tls.handshake.extensions_server_name"),
        "ask": one("http.request.method"), "uri": one("http.request.uri"), "host": one("http.host"), "code": one("http.response.code"), "phrase": one("http.response.phrase"),
        "reply": yes(v["dns.flags.response"]), "rcode": one("dns.flags.rcode"), "name": one("dns.qry.name"), "ips": [a for a in (v["dns.a"] + "," + v["dns.aaaa"]).split(",") if a],
        "icmp": one("icmp.type"), "arp": one("arp.opcode"), "info": v["_ws.col.info"],
    }


def words(r):
    """A packet as a sentence, and its color: ask, answer, locked, bad or plain."""
    k, f = r["kind"], r["flags"]
    if r["again"]:
        return "I send this again. The first one was lost.", "bad"
    if r["dup"]:
        return "I still wait for the one before.", "bad"
    if k == "ARP":
        return (f"Who has the address {r['to']}?" if r["arp"] == "1" else f"I have {r['from']}."), "plain"
    if k == "ICMP" and r["icmp"] in ("8", "0"):
        return ("Are you there?" if r["icmp"] == "8" else "Yes, I am here."), "plain"
    if k in ("DNS", "MDNS", "LLMNR") and r["name"]:
        if not r["reply"]:
            return f"What is the address of {r['name']}?", "ask"
        if r["rcode"] == "3":
            return f"There is no name {r['name']}.", "bad"
        return (f"{r['name']} is at {', '.join(r['ips'][:2])}." if r["ips"] else f"An answer about {r['name']}."), "answer"
    if r["way"] == "tcp":
        if "S" in f:
            return ("Yes. Can you hear me?" if "A" in f else "Can we talk?"), "plain"
        if "R" in f:
            return ("No. This door is closed." if "A" in f and not r["len"] else "I stop here."), "bad"
        if "1" in r["hello"]:
            return (f"I want {r['site']}. These locks I know." if r["site"] else "These locks I know."), "ask"
        if "2" in r["hello"]:
            return "We take this lock. Here is my half of the key.", "answer"
        if r["ask"]:
            return {"GET": "Please give me ", "POST": "Here is something for "}.get(r["ask"], r["ask"] + " ") + r["uri"][:80], "ask"
        if r["code"]:
            return f"{r['code']}: " + (r["phrase"] or "my answer"), "bad" if r["code"][0] in "45" else "answer"
        if LOCKED.match(k) and r["len"]:
            return "locked", "locked"
        if "F" in f:
            return "I am done.", "plain"
        if not r["len"]:
            return "I have it.", "plain"
        return "a piece of the answer" if r["p1"] < r["p2"] else "a piece of the question", "plain"
    if LOCKED.match(k):
        return "locked", "locked"
    return r["info"][:110] or k, "plain"


def lock_of(kind):
    return "locked" if LOCKED.match(kind) else "open" if kind.split("/")[0] in OPEN else "small" if kind in SMALL else ""


@functools.lru_cache(1)
def worded():
    """Values that Wireshark keeps as text, also when they look like a number (http.content_length_header)."""
    return {p[2] for p in (l.split("\t") for l in sh("tshark", "-G", "fields").splitlines()) if p[0] == "F" and p[3] == "FT_STRING"}


def quote(v):
    return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'


class Ear:
    """The record and what is known about it."""

    def __init__(self):
        self.live, self.file, self.on, self.began = None, "", "", 0
        self.shots, self.reset = 0, threading.Event()
        self.names, self.programs = {}, {}
        self.mine, self.router = [], ""
        self.clean()

    def clean(self):
        self.partners, self.packets, self.bytes, self.ports, self.kinds, self.missed = {}, 0, 0, {}, {}, 0
        self.first = self.last = 0

    def who(self):
        self.mine = [a["local"] for l in table("ip", "-j", "addr") for a in l.get("addr_info", [])]
        way = next(iter(table("ip", "-j", "route", "show", "default")), {})
        self.router = way.get("gateway", "")
        return way.get("dev", "")

    # ---- counting ----
    def take(self, r):
        self.packets += 1; self.bytes += r["size"]; self.last = r["t"]; self.first = self.first or r["t"]
        self.kinds[r["kind"]] = self.kinds.get(r["kind"], 0) + 1
        for ip in r["ips"]:
            if r["name"]:
                self.names[ip] = r["name"]
        out = r["from"] in self.mine
        far, p, own = (r["to"], r["p2"], r["p1"]) if out else (r["from"], r["p1"], r["p2"])
        if not out and r["to"] not in self.mine and r["p2"] and r["p2"] < r["p1"]:      # neither side is this computer
            far, p, own = r["to"], r["p2"], r["p1"]
        if r["site"] and out:
            self.names[far] = r["site"]
        elif r["host"] and out and not re.match(r"[\d.]+(:|$)|\[", r["host"]):
            self.names.setdefault(far, r["host"].split(":")[0])
        state = lock_of(r["kind"])
        if r["way"]:
            key = (r["way"], p)
            self.ports[key] = self.ports.get(key, 0) + 1
        if not far:
            return
        q = self.partners.setdefault(far, {"ip": far, "size": 0, "n": 0, "now": 0, "kinds": {}, "talks": {}, "program": "", "at": 0})
        q["size"] += r["size"]; q["n"] += 1; q["now"] += r["size"]; q["at"] = r["t"]
        if state:
            q["kinds"][r["kind"].split("/")[0] if state == "open" else r["kind"]] = state
        if r["way"]:
            t = q["talks"].setdefault((r["way"], own, p), {"size": 0, "n": 0, "lock": False})
            t["lock"] = t["lock"] or state == "locked"          # the other pieces of a locked talk are locked too
            t["size"] += r["size"]; t["n"] += 1
            q["program"] = self.programs.get((r["way"], own)) or q["program"]

    def title(self, ip):
        if ip == self.router:
            return "router"
        if ip in self.mine:
            return "this computer"
        if re.match(r"(22[4-9]|23\d)\.|ff|255\.255\.255\.255", ip) or ip.endswith(".255"):
            return "everyone in this network"
        return self.names.get(ip, "")

    def picture(self):
        rows = []
        for q in sorted(self.partners.values(), key=lambda q: -q["size"])[:80]:
            s = set(q["kinds"].values())
            lock = "open" if "open" in s else "locked" if "locked" in s else "small" if "small" in s else ""
            kind = max((k for k, v in q["kinds"].items() if v == lock), key=lambda k: bool(OPEN.get(k) or SMALL.get(k)), default="")
            why = OPEN.get(kind) if lock == "open" else SMALL.get(kind) if lock == "small" else None
            rows.append({"ip": q["ip"], "name": self.title(q["ip"]), "program": q["program"], "size": q["size"], "n": q["n"], "now": q["now"], "lock": lock, "kind": kind, "why": why[0] if why else "", "do": why[1] if why else "", "talks": len(q["talks"])})
            q["now"] = 0
        say(e="partners", rows=rows, packets=self.packets, size=self.bytes, locked=sum(t["size"] for q in self.partners.values() for t in q["talks"].values() if t["lock"]), secs=max(0, round(self.last - self.first)), missed=self.missed, live=self.live is not None, on=self.on, count=len(self.partners))

    # ---- listening ----
    def places(self):
        out = []
        for line in sh("dumpcap", "-D").splitlines():      # number. name (what it is)
            name = line.split(". ", 1)[-1].split(" ")[0]
            if re.match(r"(any|lo|nflog|nfqueue|bluetooth|usbmon|dbus|ciscodump|dpauxmon|randpkt|sdjournal|sshdump|udpdump|wifidump|etw)", name) and name != "lo":
                continue
            base = f"/sys/class/net/{name}"
            wifi = os.path.isdir(base + "/wireless") or os.path.isdir(base + "/phy80211")
            try:
                with open(base + "/operstate", encoding="ascii") as f:
                    up = f.read().strip() in ("up", "unknown")
            except OSError:
                up = False
            out.append({"id": name, "name": "this computer only" if name == "lo" else "wi-fi" if wifi else "cable" if name[:1] == "e" else "", "up": up})
        way = self.who()
        out.sort(key=lambda p: (p["id"] != way, not p["up"], p["id"] == "lo"))
        return out

    def listen(self, on):
        self.stop()
        if not re.fullmatch(r"[A-Za-z0-9_.:-]{1,32}", on or ""):
            return say(e="fail", text="Choose where to listen first.")
        self.forget(); self.who()
        os.makedirs(ROOM + "/live", mode=0o700, exist_ok=True)
        self.on, self.file, self.began = on, "", time.time()
        self.live = subprocess.Popen(["tshark", "-l", "-P", "-i", on, "-w", ROOM + "/live/rec.pcapng", "-b", "filesize:20000", "-b", "files:5", "-a", "duration:3600", *OUTPUT], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, errors="replace")
        threading.Thread(target=self.hear, args=(self.live,), daemon=True).start()
        threading.Thread(target=self.watch, args=(self.live,), daemon=True).start()
        say(e="live", on=on, command=f"tshark -i {on}")

    def hear(self, p):
        for line in p.stdout:
            r = row_of(line)
            if r and self.live is p:
                with gate:
                    self.take(r)
        err = p.stderr.read()
        p.wait()
        m = re.search(r"(\d+) packets? dropped", err)
        self.missed = int(m[1]) if m else 0
        if self.live is p:
            self.live = None
            if re.search(r"permission|privileges|not permitted", err, re.I):
                say(e="fail", text="You may not listen yet. Your user must be in the group wireshark. Then sign out and in once.")
            elif time.time() - self.began > 3590:
                say(e="note", text="It stopped by itself after one hour.")
            elif p.returncode not in (0, -2, -15) and not self.packets:
                say(e="fail", text=(err.strip().splitlines() or ["tshark stopped."])[-1][:200])
            self.picture()

    def watch(self, p):
        """Once a second: which program owns which door on this computer. Only your own programs have a name without a password."""
        while self.live is p:
            for line in sh("ss", "-tunpHa").splitlines():
                v = line.split()
                m = re.search(r'\(\("([^"]+)"', line)
                if m and len(v) > 5:
                    port = v[4].rsplit(":", 1)[-1]
                    if port.isdigit():
                        self.programs[(v[0], int(port))] = m[1]
            with gate:
                pass
            self.picture()
            time.sleep(1)

    def stop(self):
        p, self.live = self.live, None
        if p:
            p.send_signal(signal.SIGINT)
            try:
                p.wait(5)
            except subprocess.TimeoutExpired:
                p.kill()

    def forget(self):
        self.stop(); self.clean(); self.programs = {}; self.names = {}
        shutil.rmtree(ROOM, ignore_errors=True)

    def open(self, path, practice=False):
        self.forget()
        path = os.path.expanduser(path)
        if not os.path.isfile(path):
            return say(e="fail", text=f"There is no file {path}")
        self.who()
        if practice:
            self.mine, self.router = ["192.168.1.60"], "192.168.1.1"
        p = subprocess.run(["tshark", "-r", path, *OUTPUT], capture_output=True, text=True, errors="replace")
        rows = [r for r in map(row_of, p.stdout.splitlines()) if r]
        if not rows:
            return say(e="fail", text=(p.stderr.strip().splitlines() or ["This file has no packets."])[-1][:200])
        if not practice and not any(r["from"] in self.mine or r["to"] in self.mine for r in rows):      # a record of another computer: the busiest address is "you"
            n = {}
            for r in rows:
                for ip in (r["from"], r["to"]):
                    n[ip] = n.get(ip, 0) + 1
            n.pop("", None)
            self.mine = [max(n, key=n.get)] if n else self.mine
        self.file, self.on = path, "the practice record" if practice else os.path.basename(path)
        for r in rows:
            self.take(r)
        self.picture()

    # ---- questions about the record ----
    def shot(self):
        """One file with everything up to now. The number of a packet counts inside it."""
        if self.file:
            return self.file
        parts = sorted(glob.glob(ROOM + "/live/rec*"))
        if not parts:
            return ""
        self.shots += 1
        path = f"{ROOM}/{self.shots}.pcapng"
        subprocess.run(["mergecap", "-a", "-w", path, *parts], capture_output=True)
        for old in glob.glob(ROOM + "/*.pcapng"):
            n = os.path.basename(old)[:-7]
            if n.isdigit() and int(n) < self.shots - 2:
                os.remove(old)
        return path if os.path.isfile(path) else ""

    def read(self, path, filt, limit=0):
        """(rows, what tshark complains about)"""
        cmd = ["tshark", "-r", path, *(["-Y", filt] if filt else []), *OUTPUT]
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, errors="replace")
        rows, n = [], 0
        for line in p.stdout:
            n += 1
            if not limit or n <= limit:
                r = row_of(line)
                if r:
                    rows.append(r)
        err = p.stderr.read()
        p.wait()
        return rows, n, complaint(err) if p.returncode and not n else ""

    def show(self, ask):
        path = ask.get("file") or self.shot()
        if not path:
            return say(e="packets", id=ask.get("id"), rows=[], total=0, bad="", filter=ask.get("filter", ""), file="")
        rows, total, bad = self.read(path, ask.get("filter", ""), 4000)
        start = rows[0]["t"] if rows else 0
        out = []
        for r in rows:
            text, tone = words(r)
            if text == "I have it." and r["flags"] == "A" and out and out[-1]["flags"] == "SA":
                text = "Yes."
            me = r["from"] in self.mine
            quiet = text in ("I have it.", "locked", "a piece of the answer", "a piece of the question")
            last = out[-1] if out else None
            if ask.get("fold") and quiet and last and last["quiet"] and last["talk"] == {(r["from"], r["p1"]), (r["to"], r["p2"])}:
                last["more"] += 1; last["size"] += r["size"]
                if text != "I have it." and last["text"] != "locked":
                    last.update(text=text, tone=tone, me=me)
                continue
            out.append({"n": r["n"], "t": round(r["t"] - start, 3), "from": r["from"], "to": r["to"], "p1": r["p1"], "p2": r["p2"], "way": r["way"], "size": r["size"], "kind": r["kind"], "text": text, "tone": tone, "me": me, "more": 0, "info": r["info"][:160], "flags": r["flags"], "quiet": quiet, "talk": {(r["from"], r["p1"]), (r["to"], r["p2"])}})
        for o in out:
            del o["talk"], o["quiet"]
        names = {ip: self.title(ip) for o in out[:300] for ip in (o["from"], o["to"])}
        say(e="packets", id=ask.get("id"), rows=out[:300], total=total, bad=bad, filter=ask.get("filter", ""), file=path, names=names)

    def talks(self, ip):
        q = self.partners.get(ip)
        rows = [{"way": w, "own": a, "port": b, **t} for (w, a, b), t in q["talks"].items()] if q else []
        rows.sort(key=lambda t: -t["size"])
        v = "ipv6" if ":" in ip else "ip"
        for t in rows:
            t["filter"] = f"{v}.addr == {ip} && {t['way']}.port == {t['own']} && {t['way']}.port == {t['port']}"
        say(e="talks", ip=ip, name=self.title(ip), rows=rows[:40] or [{"way": "", "own": 0, "port": 0, "size": q["size"] if q else 0, "n": q["n"] if q else 0, "filter": f"{v}.addr == {ip}"}])

    def packet(self, path, n):
        """The layers of one packet, with a ready filter for each value."""
        try:
            root = ET.fromstring(sh("tshark", "-r", path, "-n", "-Y", f"frame.number == {int(n)}", "-T", "pdml"))
        except (ET.ParseError, ValueError):
            return say(e="packet", n=n, layers=[])
        layers = []
        for proto in root.iter("proto"):
            name = proto.get("name", "")
            if name in ("geninfo", "fake-field-wrapper", "_ws.lua"):
                continue
            fields = []
            for f in proto.iter("field"):
                key, text, v = f.get("name", ""), f.get("showname") or f.get("show") or "", f.get("show", "")
                if not key or f.get("hide") == "yes" or not text or len(fields) > 80:
                    continue
                filt = ""
                if v and len(v) < 80 and not key.startswith("_ws") and "time" not in key and "checksum" not in key:
                    bare = re.fullmatch(r"-?\d+(?:\.\d+)?|0x[0-9a-fA-F]+|True|False|\d+\.\d+\.\d+\.\d+|(?:[0-9a-f]{2}:){5}[0-9a-f]{2}|[0-9a-f]*:[0-9a-f:]+", v)
                    filt = f"{key} == {v if bare and key not in worded() else quote(v)}"
                fields.append({"text": text[:140], "filter": filt})
            layers.append({"name": proto.get("showname", name)[:120], "id": name, "fields": fields})
        say(e="packet", n=n, layers=layers)

    def follow(self, path, r):
        a, b = f"{r['from']}:{r['p1']}", f"{r['to']}:{r['p2']}"
        if ":" in r["from"]:
            a, b = f"[{r['from']}]:{r['p1']}", f"[{r['to']}]:{r['p2']}"
        text = sh("tshark", "-r", path, "-n", "-q", "-z", f"follow,{r['way'] or 'tcp'},ascii,{a},{b}")
        lines, first, side = [], "", ""
        for line in text.splitlines():
            m = re.match(r"Node 0: \[?([^\]]+)\]?:\d+$", line)
            if m:
                first = m[1]
            elif re.fullmatch(r"\t?\d+", line):
                side = "1" if line[0] == "\t" else "0"
            elif side and not line.startswith("====") and len(lines) < 400:
                lines.append({"me": (first in self.mine) == (side == "0"), "text": line.lstrip("\t")[:300]})
        junk = sum(l["text"].count(".") for l in lines) > 0.25 * max(1, sum(len(l["text"]) for l in lines))
        say(e="follow", lines=lines, locked=bool(junk and lines))

    def counts(self, filters):
        """How many packets fit each filter: one walk through the record for all of them."""
        path = self.shot()
        if not path or not filters:
            return say(e="counts", counts={})
        text = sh("tshark", "-r", path, "-n", "-q", "-z", "io,stat,0," + ",".join(filters))
        row = next((l for l in text.splitlines() if "<>" in l), "")
        n = [int(v) for v in re.findall(r"\d+", row.split("|", 2)[-1])][::2] if row else []
        say(e="counts", counts=dict(zip(filters, n)) if len(n) == len(filters) else {})

    def values(self):
        top = lambda d, n=12: sorted(d.items(), key=lambda kv: -kv[1])[:n]
        serv = lambda way, p: SERVICE.get(p, "")
        say(e="values",
            partner=[{"v": q["ip"], "name": self.title(q["ip"]), "n": q["n"]} for q in sorted(self.partners.values(), key=lambda q: -q["n"])[:14]],
            tcp=[{"v": str(p), "name": serv(w, p), "n": n} for (w, p), n in top({k: v for k, v in self.ports.items() if k[0] == "tcp"}, 14)],
            udp=[{"v": str(p), "name": serv(w, p), "n": n} for (w, p), n in top({k: v for k, v in self.ports.items() if k[0] == "udp"}, 14)],
            site=[{"v": v, "name": "", "n": self.partners.get(ip, {}).get("n", 0)} for ip, v in list(self.names.items())[:14]])

    def save(self):
        path = self.shot()
        if not path:
            return say(e="fail", text="There is nothing to save yet.")
        base = os.path.expanduser("~/Captures")
        os.makedirs(base, mode=0o700, exist_ok=True)
        to = f"{base}/{time.strftime('%Y-%m-%d_%H-%M-%S')}.pcapng"
        shutil.copyfile(path, to)
        os.chmod(to, 0o600)
        say(e="note", text=f"Saved: {to.replace(os.path.expanduser('~'), '~')}. It can hold passwords and names, so think before you share it.")

    def wireshark(self, filt):
        path = self.shot()
        if not path:
            return say(e="fail", text="There is nothing to show yet.")
        # A program of its own: it stays when this window closes or the wall restarts.
        p = subprocess.run(["systemd-run", "--user", "--quiet", "--collect", "--slice=app.slice", shutil.which("wireshark") or "wireshark", "-r", path, *(["-Y", filt] if filt else [])], capture_output=True, text=True)
        if p.returncode:
            say(e="fail", text=("Wireshark did not start. " + p.stderr.strip())[:200])

    # ---- lessons ----
    def answer(self, n, text):
        """Is the answer right? For a filter, the packets decide, not the letters: any filter that shows the same ones is right."""
        with open(HERE + "/lessons.json", encoding="utf-8") as f:
            task = json.load(f)[n].get("task") or {}
        file = HERE + "/practice.pcap"
        if "right" in task:
            clean = lambda s: re.sub(r"[^a-z0-9.]", "", s.lower())
            return say(e="answer", n=n, good=clean(text) in [clean(v) for v in task["right"]], bad="", text="" if text.strip() else "Write your answer first.")
        rows, total, bad = self.read(file, text)
        want, _, _ = self.read(file, task.get("filter", ""))
        have, want = {r["n"] for r in rows}, {r["n"] for r in want}
        good = bool(text.strip()) and not bad and have == want
        near = "" if good or bad or not text.strip() else "This shows nothing yet." if not have else f"This shows {len(have - want)} packets too many." if want <= have else f"Good, but {len(want - have)} packets are missing." if have <= want else f"{len(have & want)} are right, {len(have - want)} do not belong here, and {len(want - have)} are missing."
        say(e="answer", n=n, good=good, bad=bad, text=near)


SERVICE = {20: "files", 21: "files (FTP)", 22: "ssh", 23: "telnet", 25: "mail", 53: "names", 67: "addresses (DHCP)", 68: "addresses (DHCP)", 80: "web without a lock", 110: "mail", 123: "time", 143: "mail", 443: "web with a lock", 445: "shared folders", 465: "mail with a lock", 587: "mail", 631: "printer", 853: "names with a lock", 993: "mail with a lock", 1900: "who is there", 3389: "remote desktop", 5353: "names nearby", 8080: "web without a lock"}


def complaint(err):
    text = " ".join(l.replace("tshark: ", "") for l in err.splitlines() if l.strip() and "Running as user" not in l and not re.fullmatch(r"\s*[\^~]+\s*", l))
    m = re.search(r'"([^"]+)" is not a valid protocol or protocol field', text)
    if m:
        return f"Wireshark does not know the word {m[1]}."
    return ("Wireshark does not understand this yet: " + text)[:220] if text else "Wireshark does not understand this yet."


def serve():
    ear = Ear()
    def bye(*_):
        ear.forget()
        os._exit(0)
    signal.signal(signal.SIGTERM, bye)
    signal.signal(signal.SIGHUP, bye)
    say(e="ready", places=ear.places(), tools=bool(shutil.which("tshark")), may=os.access("/run/wrappers/bin/dumpcap", os.X_OK) or not os.path.exists("/run/wrappers/bin/dumpcap"))
    for line in sys.stdin:
        try:
            a = json.loads(line)
            do = a.get("do")
            if do == "listen": ear.listen(a.get("on"))
            elif do == "stop": ear.stop(); ear.picture()
            elif do == "places": say(e="places", places=ear.places())
            elif do == "practice": ear.open(HERE + "/practice.pcap", True)
            elif do == "open": ear.open(a.get("file", ""))
            elif do == "forget": ear.forget(); ear.picture()
            elif do == "packets": ear.show(a)
            elif do == "talks": ear.talks(a["ip"])
            elif do == "packet": ear.packet(a["file"], a["n"])
            elif do == "follow": ear.follow(a["file"], a["row"])
            elif do == "counts": ear.counts(a["filters"])
            elif do == "values": ear.values()
            elif do == "save": ear.save()
            elif do == "wireshark": ear.wireshark(a.get("filter", ""))
            elif do == "answer": ear.answer(a["n"], a.get("text", ""))
        except Exception as e:      # one wrong order must not end the window
            say(e="fail", text=f"{type(e).__name__}: {e}"[:200])
    bye()


if sys.argv[1:] == ["serve"]:
    serve()
elif sys.argv[1:2] == ["check"] and len(sys.argv) == 3:
    p = subprocess.run(["tshark", "-r", HERE + "/practice.pcap", "-Y", sys.argv[2], "-c", "1"], capture_output=True, text=True)
    print("ok" if p.returncode == 0 else complaint(p.stderr))
    sys.exit(p.returncode != 0)
else:
    print(__doc__)
    sys.exit(2)
