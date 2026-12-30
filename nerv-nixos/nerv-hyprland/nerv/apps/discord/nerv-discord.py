"""The link between the Discord window of NERV and the Discord program. It uses only the local interface of Discord (RPC) and changes nothing in Discord.

nerv-discord setup     save the number of your own Discord application in the password store
nerv-discord forget    delete it, and the permission that Discord gave
nerv-discord watch     used by the window: JSON lines out, JSON lines in
"""
import asyncio
import base64
import getpass
import hashlib
import io
import json
import os
import re
import secrets
import shutil
import ssl
import struct
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid

TOKEN = "https://discord.com/api/oauth2/token"
PICTURES = ("cdn.discordapp.com", "media.discordapp.net")      # the only places that a picture may come from
RUN = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
KEPT = (os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")) + "/nerv/discord.json"      # the last server and channel
CA = "/etc/ssl/certs/ca-certificates.crt"
# With messages.read you see text. If Discord refuses it, the call still works.
WANTED = [["identify", "rpc", "messages.read"], ["identify", "rpc"]]


# ---------- the password store ----------
def load(kind):
    try:
        got = subprocess.run(["secret-tool", "lookup", "service", "nerv-discord", "kind", kind], capture_output=True, text=True, timeout=60)
        return json.loads(got.stdout) if got.returncode == 0 and got.stdout else None
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None


def save(kind, value):
    subprocess.run(["secret-tool", "store", "--label", f"NERV: Discord ({kind})", "service", "nerv-discord", "kind", kind], input=json.dumps(value), text=True, check=True, timeout=120)


def drop(kind):
    subprocess.run(["secret-tool", "clear", "service", "nerv-discord", "kind", kind], timeout=60)


# ---------- the internet: only Discord itself ----------
def fetch(url, form=None, limit=8_000_000):
    head = {"User-Agent": "nerv-discord (local window, 1.0)"}
    data = urllib.parse.urlencode(form).encode() if form else None
    ctx = ssl.create_default_context(cafile=CA if os.path.exists(CA) else None)
    with urllib.request.urlopen(urllib.request.Request(url, data, head), timeout=20, context=ctx) as r:
        body = r.read(limit + 1)
    if len(body) > limit:
        raise ValueError("too large")
    return body


def token(app, **form):
    form["client_id"] = app["id"]
    if app.get("secret"):
        form["client_secret"] = app["secret"]
    try:
        t = json.loads(fetch(TOKEN, form))
    except urllib.error.HTTPError as e:
        raise Refused("discord.com refused the number: " + e.read(300).decode(errors="replace")) from None
    t["ends"] = time.time() + t.get("expires_in", 0)
    save("permission", t)
    return t


def picture(url, side):
    """A small copy of a picture, drawn new outside of the wall program. It stays in memory until you log out."""
    part = urllib.parse.urlsplit(url)
    if part.scheme != "https" or part.hostname not in PICTURES:
        return None
    os.makedirs(f"{RUN}/nerv-discord", mode=0o700, exist_ok=True)
    path = f"{RUN}/nerv-discord/{hashlib.sha256(f'{side} {part.path}'.encode()).hexdigest()[:32]}.png"
    if not os.path.exists(path):
        from PIL import Image
        with Image.open(io.BytesIO(fetch(url))) as im:
            if im.width * im.height > 40_000_000:
                return None
            im = im.convert("RGBA")
            im.thumbnail((side, side))
            im.save(path + ".new", "PNG")
        os.replace(path + ".new", path)
    return path


class Refused(Exception):
    pass


class Gone(Exception):
    pass


# ---------- the local door of Discord ----------
def door():
    for d in (RUN, os.environ.get("TMPDIR"), "/tmp", RUN + "/app/com.discordapp.Discord", RUN + "/snap.discord"):
        for n in range(10):
            p = f"{d}/discord-ipc-{n}"
            if d and os.path.exists(p):
                yield p


def say(**k):
    try:
        print(json.dumps(k), flush=True)
    except BrokenPipeError:
        os._exit(0)


def plain(m, names, me):
    """One message, as the window needs it."""
    who = m.get("author") or {}
    text = m.get("content") if isinstance(m.get("content"), str) else ""
    known = {u.get("id"): u.get("global_name") or u.get("username") for u in m.get("mentions") or [] if isinstance(u, dict)}
    hit = m.get("mention_everyone") is True or me in known or f"<@{me}>" in text or f"<@!{me}>" in text
    text = re.sub(r"<@!?(\d+)>", lambda x: "@you" if x[1] == me else "@" + (known.get(x[1]) or names.get(x[1]) or "someone"), text)
    text = re.sub(r"<a?(:\w+:)\d+>", r"\1", re.sub(r"<#(\d+)>", lambda x: "#" + names.get(x[1], "channel"), text))
    files = [f for f in m.get("attachments") or [] if isinstance(f, dict)]
    shown = next((f for f in files if str(f.get("content_type", "")).startswith("image/") and f.get("size", 0) < 8_000_000), None)
    return {"id": m.get("id"), "who": who.get("id"), "name": m.get("nick") or who.get("global_name") or who.get("username") or "?", "face": who.get("avatar"), "time": m.get("timestamp") or "", "text": text[:4000],
            "files": [str(f.get("filename", "file"))[:80] for f in files], "url": shown and (shown.get("proxy_url") or shown.get("url")), "hit": hit}


class Link:
    def __init__(self):
        self.wait, self.names, self.me, self.guild, self.channel, self.voice, self.on = {}, {}, "", "", "", "", set()
        self.out, self.jobs, self.held = None, set(), False
        try:
            with open(KEPT) as f:
                self.kept = json.load(f)
        except (OSError, ValueError):
            self.kept = {}

    # --- frames: number of the kind, length, JSON ---
    def send(self, op, body):
        raw = json.dumps(body).encode()
        self.out.write(struct.pack("<II", op, len(raw)) + raw)

    async def frame(self):
        try:
            op, size = struct.unpack("<II", await self.inp.readexactly(8))
            if size > 32_000_000:
                raise Gone("a frame is too large")
            return op, json.loads(await self.inp.readexactly(size))
        except (asyncio.IncompleteReadError, ConnectionError, ValueError) as e:
            raise Gone(str(e)) from None

    async def ask(self, cmd, args=None, evt=None, limit=15):
        key = str(uuid.uuid4())
        self.wait[key] = asyncio.get_running_loop().create_future()
        self.send(1, {"cmd": cmd, "nonce": key, "args": args or {}, **({"evt": evt} if evt else {})})
        try:
            r = await asyncio.wait_for(self.wait[key], limit)
        except asyncio.TimeoutError:
            raise Refused(f"no answer to {cmd}") from None
        finally:
            self.wait.pop(key, None)
        if r.get("evt") == "ERROR":
            raise Refused(str((r.get("data") or {}).get("message") or "refused"))
        return r.get("data") or {}

    async def read(self):
        while True:
            op, d = await self.frame()
            if op == 3:
                self.send(4, d)
            elif op == 2:
                raise Refused(str(d.get("message") or "Discord closed the door"))
            elif op == 1:
                f = self.wait.get(d.get("nonce"))
                if f and not f.done():
                    f.set_result(d)
                elif d.get("cmd") == "DISPATCH":
                    self.event(d.get("evt"), d.get("data") or {})

    def later(self, work):
        async def run():
            try:
                await work
            except Refused as e:
                say(t="note", text=str(e))
        t = asyncio.create_task(run())
        self.jobs.add(t)
        t.add_done_callback(self.jobs.discard)

    async def listen(self, events, channel=None):
        for e in events:
            if (e, channel) not in self.on:
                await self.ask("SUBSCRIBE", {"channel_id": channel} if channel else {}, e)
                self.on.add((e, channel))

    async def deaf(self, channel):
        for e, c in [x for x in self.on if x[1] == channel]:
            self.on.discard((e, c))
            await self.ask("UNSUBSCRIBE", {"channel_id": c}, e)

    # --- what Discord tells ---
    def event(self, evt, d):
        if evt == "MESSAGE_CREATE":
            where, m = str(d.get("channel_id")), plain(d.get("message") or {}, self.names, self.me)
            say(t="message", channel=where, message=m)
            if where == self.channel:
                self.later(self.pictures([m]))
        elif evt == "SPEAKING_START":
            say(t="speaks", who=d.get("user_id"), on=True)
        elif evt == "SPEAKING_STOP":
            say(t="speaks", who=d.get("user_id"), on=False)
        elif evt in ("VOICE_STATE_CREATE", "VOICE_STATE_UPDATE"):
            self.person(d)
        elif evt == "VOICE_STATE_DELETE":
            say(t="left", who=(d.get("user") or {}).get("id"))
        elif evt == "VOICE_CHANNEL_SELECT":
            self.later(self.call(d.get("channel_id"), True))
        elif evt == "VOICE_SETTINGS_UPDATE":
            self.mine(d)

    def mine(self, d):
        # held: the mute came from this window. Discord takes it back when this door closes, so the window keeps the door open.
        self.held = self.held and (d.get("mute") is True or d.get("deaf") is True)
        say(t="mine", mute=d.get("mute") is True, deaf=d.get("deaf") is True, held=self.held)

    def person(self, d):
        u, v = d.get("user") or {}, d.get("voice_state") or {}
        self.names[u.get("id")] = d.get("nick") or u.get("global_name") or u.get("username") or "?"
        say(t="person", who=u.get("id"), name=self.names[u.get("id")], mute=bool(v.get("mute") or v.get("self_mute") or v.get("suppress")), deaf=bool(v.get("deaf") or v.get("self_deaf")))
        self.later(self.face(u.get("id"), u.get("avatar")))

    async def face(self, who, mark):
        if re.fullmatch(r"\d+", str(who)) and re.fullmatch(r"\w+", str(mark or "")):
            await self.show(f"https://cdn.discordapp.com/avatars/{who}/{mark}.png?size=128", 128, t="face", who=who)

    async def show(self, url, side, **k):
        try:
            path = await asyncio.to_thread(picture, url, side)
        except Exception:      # no picture is no reason to stop
            return
        if path:
            say(path=path, **k)

    async def pictures(self, rows):
        faces = {m["who"]: m["face"] for m in rows if m["face"]}
        await asyncio.gather(*[self.face(a, b) for a, b in faces.items()], *[self.show(m["url"], 900, t="shot", id=m["id"]) for m in rows[-12:] if m["url"]])

    # --- what you ask for ---
    async def call(self, where, fresh=False):
        if self.voice and self.voice != where:
            await self.deaf(self.voice)
        self.voice = where or ""
        c = await self.ask("GET_SELECTED_VOICE_CHANNEL") if where or not fresh else {}
        self.voice = str(c.get("id") or "")
        say(t="call", id=self.voice, name=str(c.get("name") or ""), fresh=fresh)
        if not self.voice:
            return
        for v in c.get("voice_states") or []:
            self.person(v)
        await self.listen(["VOICE_STATE_CREATE", "VOICE_STATE_UPDATE", "VOICE_STATE_DELETE", "SPEAKING_START", "SPEAKING_STOP"], self.voice)

    async def server(self, want):
        old, self.guild = self.guild, want
        if old and old != want:
            for c in {c for e, c in self.on if e == "MESSAGE_CREATE"}:
                await self.deaf(c)
        rows = [c for c in (await self.ask("GET_CHANNELS", {"guild_id": want})).get("channels") or [] if c.get("type") in (0, 5)]
        self.names.update({c["id"]: c.get("name", "") for c in rows})
        say(t="channels", server=want, rows=[{"id": c["id"], "name": c.get("name", "")} for c in rows])
        if rows:
            await self.text(self.kept.get(want) if self.kept.get(want) in [c["id"] for c in rows] else rows[0]["id"])
        for c in rows[:40]:      # for the numbers beside the names. A channel that you may not read says no.
            try:
                await self.listen(["MESSAGE_CREATE"], c["id"])
            except Refused:
                pass

    async def text(self, want):
        self.channel = want
        self.kept.update({"server": self.guild, self.guild: want})
        try:
            os.makedirs(os.path.dirname(KEPT), exist_ok=True)
            with open(KEPT, "w") as f:
                json.dump(self.kept, f)
        except OSError:
            pass
        c = await self.ask("GET_CHANNEL", {"channel_id": want})
        rows = sorted((plain(m, self.names, self.me) for m in c.get("messages") or []), key=lambda m: m["time"])[-50:]
        if want == self.channel:
            say(t="messages", channel=want, topic=str(c.get("topic") or "")[:200], rows=rows)
            await self.pictures(rows)

    async def order(self, d):
        do = d.get("do")
        if do == "server":
            await self.server(str(d["id"]))
        elif do == "channel":
            await self.text(str(d["id"]))
        elif do == "answer":
            await self.ask("SELECT_TEXT_CHANNEL", {"channel_id": self.channel})
            say(t="answer")
        elif do in ("mute", "deaf"):
            got = await self.ask("SET_VOICE_SETTINGS", {do: d.get("on") is True})
            self.held = True
            self.mine(got)

    # --- permission ---
    async def permission(self, app):
        t = await asyncio.to_thread(load, "permission")
        if t and t.get("ends", 0) < time.time() + 60:
            try:
                t = await asyncio.to_thread(lambda: token(app, grant_type="refresh_token", refresh_token=t.get("refresh_token", "")))
            except Refused:
                t = None
        if t:
            try:
                return await self.ask("AUTHENTICATE", {"access_token": t["access_token"]})
            except Refused:
                pass
        last = None
        for scopes in WANTED:
            proof = secrets.token_urlsafe(48)
            mark = base64.urlsafe_b64encode(hashlib.sha256(proof.encode()).digest()).decode().rstrip("=")
            say(t="link", state="ask")
            try:
                got = await self.ask("AUTHORIZE", {"client_id": app["id"], "scopes": scopes, "code_challenge": mark, "code_challenge_method": "S256"}, limit=300)
            except Refused as e:
                last = e
                if "denied" in str(e).lower():      # you said no: do not ask again
                    break
                continue
            t = await asyncio.to_thread(lambda: token(app, grant_type="authorization_code", code=got["code"], redirect_uri="http://localhost", code_verifier=proof))
            return await self.ask("AUTHENTICATE", {"access_token": t["access_token"]})
        raise last

    async def run(self, orders):
        app = await asyncio.to_thread(load, "number")
        if not app:
            return say(t="link", state="number")
        for path in door():
            try:
                self.inp, self.out = await asyncio.open_unix_connection(path)
                break
            except OSError:
                continue
        else:
            return say(t="link", state="closed")
        reader = None
        try:
            self.send(0, {"v": 1, "client_id": app["id"]})
            op, d = await asyncio.wait_for(self.frame(), 15)
            if op == 2 or d.get("evt") != "READY":
                raise Refused(str(d.get("message") or "Discord does not know this number"))
            reader = asyncio.create_task(self.read())
            work = asyncio.create_task(self.serve(app, orders))
            done, _ = await asyncio.wait({reader, work}, return_when=asyncio.FIRST_COMPLETED)
            work.cancel()
            for t in done:
                t.result()
        except asyncio.TimeoutError:
            raise Gone("Discord does not answer") from None
        finally:
            if reader:
                reader.cancel()
            self.out.close()

    async def serve(self, app, orders):
        got = await self.permission(app)
        self.me = str((got.get("user") or {}).get("id", ""))
        reads = "messages.read" in (got.get("scopes") or [])
        say(t="link", state="ready", me=self.me, reads=reads)
        await self.listen(["VOICE_CHANNEL_SELECT", "VOICE_SETTINGS_UPDATE"])
        await self.call(None)
        self.mine(await self.ask("GET_VOICE_SETTINGS"))
        if reads:
            rows = (await self.ask("GET_GUILDS")).get("guilds") or []
            say(t="servers", rows=[{"id": g["id"], "name": g.get("name", "")} for g in rows])
            if rows:
                self.later(self.server(self.kept.get("server") if self.kept.get("server") in [g["id"] for g in rows] else rows[0]["id"]))
        while True:
            self.later(self.order(await orders.get()))


async def watch():
    loop, inp, orders = asyncio.get_running_loop(), asyncio.StreamReader(), asyncio.Queue()
    await loop.connect_read_pipe(lambda: asyncio.StreamReaderProtocol(inp), sys.stdin)

    async def listen():
        while line := await inp.readline():
            try:
                d = json.loads(line)
            except ValueError:
                continue
            await orders.put(d)
        os._exit(0)
    keep = asyncio.create_task(listen())      # noqa: F841 (must stay referenced)
    while True:
        link = Link()
        try:
            await link.run(orders)
            pause = 2
        except Refused as e:
            say(t="link", state="refused", note=str(e)[:300])
            pause = None
        except (Gone, OSError) as e:
            say(t="link", state="closed", note=str(e)[:200])
            pause = 2
        while not orders.empty():
            orders.get_nowait()
        if pause:
            await asyncio.sleep(pause)
        else:      # wait until you ask for another try
            while (await orders.get()).get("do") != "again":
                pass


def setup():
    print(__doc__.split("\n")[0] + "\n\n"
          "Discord allows this only for an application of your own. It is free and takes about two minutes:\n\n"
          "  1. Open https://discord.com/developers/applications and press New Application. Any name is good, for example nerv.\n"
          "  2. Open OAuth2 on the left. Under Redirects, add exactly: http://localhost\n"
          "  3. Copy the Client ID. Press Reset Secret and copy the Client Secret.\n")
    while not re.fullmatch(r"\d{15,22}", number := input("Client ID: ").strip()):
        print("That is not a Client ID. It has 17 to 20 digits.")
    secret = getpass.getpass("Client Secret (you see nothing while you type or paste): ").strip()
    drop("permission")
    save("number", {"id": number, "secret": secret})
    print("\nSaved in your password store. Open the Discord window: Discord itself then asks you for permission once.")


if __name__ == "__main__":
    what = sys.argv[1:]
    if not shutil.which("secret-tool"):
        sys.exit("secret-tool is missing")
    try:
        if what == ["watch"]:
            asyncio.run(watch())
        elif what == ["setup"]:
            setup()
        elif what == ["forget"]:
            drop("permission"), drop("number")
            print("Deleted. To end the permission at Discord too: Discord, Settings, Authorized Apps.")
        else:
            sys.exit(__doc__)
    except (KeyboardInterrupt, EOFError):
        sys.exit(1)
    except subprocess.CalledProcessError:
        sys.exit("The password store did not accept it. Is it unlocked?")
