"""Writes the practice record of the lessons of Listen: python practice.py OUT.pcap   (needs scapy and openssl)

Every packet is built here. The addresses are reserved for examples, so the record shows nobody's traffic. The TLS talk is a real one, made by the ssl module.
"""
import os
import ssl
import subprocess
import sys
import tempfile

from scapy.all import ARP, DNS, DNSQR, DNSRR, ICMP, IP, TCP, UDP, Ether, Raw, wrpcap

ME, ROUTER, NAS, PRINTER = "192.168.1.60", "192.168.1.1", "192.168.1.20", "192.168.1.31"
ORG, VIDEO, SLOW = "198.51.100.7", "203.0.113.40", "203.0.113.99"
MAC = {ME: "02:00:00:00:00:60", ROUTER: "02:00:00:00:00:01", NAS: "02:00:00:00:00:20", PRINTER: "02:00:00:00:00:31"}
out, now = [], [1798700000.0]


def put(p, src, dst, wait=0.0):
    now[0] += wait
    p = Ether(src=MAC.get(src, MAC[ROUTER]), dst=MAC.get(dst, MAC[ROUTER])) / p
    p.time = now[0]
    out.append(p)


class Talk:
    def __init__(self, you, port, own, way=0.018):
        self.you, self.port, self.own, self.way = you, port, own, way
        self.seq = {ME: 1000 + own, you: 500000 + own}

    def send(self, src, flags="PA", data=b"", wait=None, seq=None):
        dst = self.you if src == ME else ME
        ports = (self.own, self.port) if src == ME else (self.port, self.own)
        s = self.seq[src] if seq is None else seq
        t = TCP(sport=ports[0], dport=ports[1], flags=flags, seq=s, ack=self.seq[dst] if "A" in flags else 0, window=64240)
        put(IP(src=src, dst=dst, ttl=64 if src == ME else 57) / t / (Raw(data) if data else b""), src, dst, self.way if wait is None else wait)
        if seq is None:
            self.seq[src] += len(data) + ("S" in flags or "F" in flags)

    def greet(self):
        self.send(ME, "S"); self.send(self.you, "SA"); self.send(ME, "A", wait=0.0001)

    def leave(self):
        self.send(ME, "FA", wait=0.2); self.send(self.you, "FA"); self.send(ME, "A", wait=0.0001)


def name(n, ask, answer, wait=0.012):
    q = DNSQR(qname=ask)
    put(IP(src=ME, dst=ROUTER) / UDP(sport=40000 + n, dport=53) / DNS(id=n, rd=1, qd=q), ME, ROUTER, 0.4)
    a = DNS(id=n, qr=1, rd=1, ra=1, rcode=0 if answer else 3, qd=q, an=DNSRR(rrname=ask, ttl=300, rdata=answer) if answer else None)
    put(IP(src=ROUTER, dst=ME) / UDP(sport=53, dport=40000 + n) / a, ROUTER, ME, wait)


def web(t, ask, answer, wait=0.03):
    t.send(ME, data=ask, wait=0.001); t.send(t.you, "A"); t.send(t.you, data=answer, wait=wait); t.send(ME, "A", wait=0.0001)


def tls(t, host):
    with tempfile.TemporaryDirectory() as d:
        crt, key = os.path.join(d, "c"), os.path.join(d, "k")
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "30", "-subj", f"/CN={host}", "-keyout", key, "-out", crt], check=True, capture_output=True)
        sc = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); sc.load_cert_chain(crt, key)
    cc = ssl.create_default_context(); cc.check_hostname = False; cc.verify_mode = ssl.CERT_NONE
    ci, co, si, so = (ssl.MemoryBIO() for _ in range(4))
    c, s = cc.wrap_bio(ci, co, server_hostname=host), sc.wrap_bio(si, so, server_side=True)

    def step(f):
        try:
            f()
        except ssl.SSLWantReadError:
            pass

    def carry(src, bio, to):
        data = bio.read()
        to.write(data)
        for i in range(0, len(data), 1400):
            t.send(src, data=data[i:i + 1400], wait=0.018 if i == 0 else 0.0002)
        if data:
            t.send(t.you if src == ME else ME, "A", wait=0.0002)

    step(c.do_handshake); carry(ME, co, si)
    step(s.do_handshake); carry(t.you, so, ci)
    step(c.do_handshake); carry(ME, co, si); step(s.do_handshake); carry(t.you, so, ci)
    c.write(b"GET /film HTTP/1.1\r\nHost: " + host.encode() + b"\r\n\r\n"); carry(ME, co, si)
    for _ in range(4):
        s.write(os.urandom(14000)); carry(t.you, so, ci)


# --- the computer finds its router, and says hello ---
put(ARP(op=1, hwsrc=MAC[ME], psrc=ME, pdst=ROUTER), ME, ROUTER)
put(ARP(op=2, hwsrc=MAC[ROUTER], psrc=ROUTER, hwdst=MAC[ME], pdst=ME), ROUTER, ME, 0.002)
for i in range(2):
    put(IP(src=ME, dst=ROUTER) / ICMP(type=8, id=7, seq=i) / Raw(b"hello"), ME, ROUTER, 0.5)
    put(IP(src=ROUTER, dst=ME) / ICMP(type=0, id=7, seq=i) / Raw(b"hello"), ROUTER, ME, 0.002)

# --- a page without a lock, with a login ---
name(1, "example.org", ORG)
t = Talk(ORG, 80, 50001); t.greet()
web(t, b"GET / HTTP/1.1\r\nHost: example.org\r\n\r\n", b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: 37\r\n\r\n<h1>Welcome</h1><a href=/login>Log in")
form = b"name=shinji&password=unit01"
web(t, b"POST /login HTTP/1.1\r\nHost: example.org\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: %d\r\n\r\n%s" % (len(form), form), b"HTTP/1.1 302 Found\r\nLocation: /home\r\nContent-Length: 0\r\n\r\n")
t.leave()

# --- the same kind of page with a lock ---
name(2, "video.example.net", VIDEO)
t = Talk(VIDEO, 443, 50002); t.greet(); tls(t, "video.example.net"); t.leave()

# --- a name that does not exist, and a page on the printer ---
name(3, "nosuch.example.org", "")
t = Talk(PRINTER, 631, 50003, 0.002); t.greet()
web(t, b"POST /ipp/print HTTP/1.1\r\nHost: printer.local:631\r\nContent-Type: application/ipp\r\nContent-Length: 9\r\n\r\n\x02\x00\x00\x0b\x00\x00\x00\x01\x03", b"HTTP/1.1 200 OK\r\nContent-Type: application/ipp\r\nContent-Length: 9\r\n\r\n\x02\x00\x00\x00\x00\x00\x00\x01\x03")
t.leave()

# --- a slow page: the name takes long, and three packets are lost on the way ---
name(4, "slow.example.com", SLOW, 0.35)
t = Talk(SLOW, 80, 50004, 0.09); t.greet()
t.send(ME, data=b"GET /big HTTP/1.1\r\nHost: slow.example.com\r\n\r\n", wait=0.001); t.send(SLOW, "A")
body = b"HTTP/1.1 200 OK\r\nContent-Length: 12600\r\n\r\n" + b"." * 12600
parts = [body[i:i + 1400] for i in range(0, len(body), 1400)]
start = t.seq[SLOW]
for lost in (2, 5, 7):
    assert lost < len(parts)
at = start
for i, p in enumerate(parts):
    if i in (2, 5, 7):
        t.seq[SLOW] += len(p)                      # this one never arrives
    else:
        t.send(SLOW, data=p, wait=0.09 if i == 0 else 0.002)
        whole, t.seq[SLOW] = t.seq[SLOW], start + 1400 * min(i + 1, 2)      # the computer still says: I wait for the lost one
        t.send(ME, "A", wait=0.0001); t.seq[SLOW] = whole
end = t.seq[SLOW]
for k, i in enumerate((2, 5, 7)):
    t.send(SLOW, data=parts[i], wait=0.3, seq=start + 1400 * i)
    t.seq[SLOW] = (start + 1400 * (5, 7, 0)[k]) if k < 2 else end
    t.send(ME, "A", wait=0.0001); t.seq[SLOW] = end
t.leave()

# --- your own quick scan of the NAS: 25 doors, three are open ---
DOORS = [21, 22, 23, 25, 53, 80, 110, 111, 135, 139, 143, 199, 256, 443, 445, 554, 587, 993, 995, 1025, 1720, 1723, 3306, 3389, 5900]
for i, d in enumerate(DOORS):
    t = Talk(NAS, d, 51000 + i, 0.001); t.send(ME, "S")
    if d in (22, 80, 445):
        t.send(NAS, "SA"); t.send(ME, "R", wait=0.0001)
    else:
        t.send(NAS, "RA")

wrpcap(sys.argv[1], out)
print(len(out), "packets")
