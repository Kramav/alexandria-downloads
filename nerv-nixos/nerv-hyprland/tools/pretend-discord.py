"""A pretend Discord for the test machine: the local door, and the two web addresses that the window uses. MODE in /tmp/discord-mode: yes, no-text, no."""
import asyncio, io, json, os, ssl, struct, sys, time, urllib.parse
from PIL import Image
LOG = open("/tmp/discord-said", "a", buffering=1)
mode = lambda: open("/tmp/discord-mode").read().strip()
note = lambda *a: LOG.write(json.dumps(a) + "\n")
user = lambda i, n, a="abc": {"id": str(i), "username": n.lower(), "global_name": n, "avatar": a}
U = {1: user(1, "Mira"), 2: user(2, "Tomas"), 3: user(3, "Alice"), 4: user(4, "Jun", None)}
now = lambda back=0: time.strftime("%Y-%m-%dT%H:%M:%S+00:00", time.gmtime(time.time() - back))
msg = lambda i, u, text, back=0, **k: {"id": str(i), "content": text, "author": U[u], "timestamp": now(back), "mentions": [], "attachments": [], **k}
voice = lambda u, **k: {"user": U[u], "nick": None, "voice_state": {"mute": False, "deaf": False, "self_mute": False, "self_deaf": False, "suppress": False, **k}}
ROWS = [msg(1, 1, "The new wall is running on my old laptop now.", 900), msg(2, 2, "<b>Did you</b> keep the lines on? <@4> asked too.", 800, mentions=[U[4]]),
        msg(3, 4, "Look at this.", 500, attachments=[{"filename": "restart.png", "size": 9000, "content_type": "image/png", "url": "https://cdn.discordapp.com/attachments/1/restart.png"}]),
        msg(4, 1, "", 400, attachments=[{"filename": "trap.png", "size": 10, "content_type": "image/png", "url": "https://films.example.com/trap.png"}]), msg(5, 2, "<@3> are we playing tonight?", 60)]
me = {"mute": False, "deaf": False}
doors = set()

async def client(r, w):
    on, own = set(), {"mute": False}
    async def send(d, op=1):
        raw = json.dumps(d).encode(); w.write(struct.pack("<II", op, len(raw)) + raw); await w.drain()
    async def tell(evt, d, ch=None):
        if (evt, ch) in on: await send({"cmd": "DISPATCH", "evt": evt, "data": d})
    try:
        op, n = struct.unpack("<II", await r.readexactly(8)); d = json.loads(await r.readexactly(n)); note("hello", d)
        if d["client_id"] != "123456789012345678": return await send({"code": 4000, "message": "Invalid Client ID"}, 2)
        await send({"cmd": "DISPATCH", "evt": "READY", "data": {"v": 1}}); await send({"n": 7}, 3); ok = False; doors.add(tell)
        while True:
            op, n = struct.unpack("<II", await r.readexactly(8)); d = json.loads(await r.readexactly(n))
            if op == 4: note("pong", d); continue
            c, a = d["cmd"], d.get("args") or {}; note(c, a, d.get("evt")); out, bad = {}, None
            if c == "AUTHORIZE":
                scopes = a["scopes"]
                if mode() == "no": bad = "OAuth2 Error: access_denied"
                elif mode() == "no-text" and "messages.read" in scopes: bad = "OAuth2 Error: invalid_scope"
                else: out = {"code": "code-" + "+".join(scopes)}
            elif c == "AUTHENTICATE":
                if a["access_token"].startswith("good:"): ok = True; out = {"user": U[3], "scopes": a["access_token"][5:].split("+")}
                else: bad = "Invalid OAuth2 access token"
            elif not ok: bad = "Not authenticated or invalid scope"
            elif c == "SUBSCRIBE": on.add((d["evt"], a.get("channel_id"))); out = {"evt": d["evt"]}
            elif c == "UNSUBSCRIBE": on.discard((d["evt"], a.get("channel_id")))
            elif c == "GET_GUILDS": out = {"guilds": [{"id": "10", "name": "Night Shift"}, {"id": "20", "name": "Empty House"}]}
            elif c == "GET_CHANNELS": out = {"channels": [{"id": "11", "name": "general", "type": 0}, {"id": "12", "name": "games", "type": 0}, {"id": "13", "name": "Lounge", "type": 2}] if a["guild_id"] == "10" else []}
            elif c == "GET_CHANNEL": out = {"id": a["channel_id"], "name": "general", "type": 0, "messages": list(reversed(ROWS)) if a["channel_id"] == "11" else []}
            elif c == "GET_SELECTED_VOICE_CHANNEL": out = CALL if CALL else None
            elif c == "GET_VOICE_SETTINGS": out = me
            elif c == "SET_VOICE_SETTINGS": me.update(a); own["mute"] = any(me.values()); out = dict(me)
            elif c == "SELECT_TEXT_CHANNEL": out = {}
            await send({"cmd": c, "nonce": d["nonce"], "evt": "ERROR" if bad else None, "data": {"code": 4006, "message": bad} if bad else out})
    except (asyncio.IncompleteReadError, ConnectionError): pass
    finally:
        doors.discard(tell); w.close()
        if own["mute"]: me.update(mute=False, deaf=False); note("mute taken back")      # as the real one

CALL = None
async def orders(r, w):
    global CALL
    d = json.loads(await r.readline()); do = d["do"]
    if do == "join": CALL = {"id": "13", "name": "Lounge", "type": 2, "voice_states": [voice(1), voice(3), voice(4, self_mute=True)]}
    if do == "end": CALL = None
    for t in list(doors):
        if do in ("join", "end"): await t("VOICE_CHANNEL_SELECT", {"channel_id": "13" if CALL else None, "guild_id": "10"})
        if do == "speak": await t("SPEAKING_START" if d["on"] else "SPEAKING_STOP", {"user_id": str(d["who"])}, "13")
        if do == "come": await t("VOICE_STATE_CREATE", voice(2), "13")
        if do == "leave": await t("VOICE_STATE_DELETE", voice(1), "13")
        if do == "write": await t("MESSAGE_CREATE", {"channel_id": d["channel"], "message": msg(int(time.time()), 1, d["text"])}, d["channel"])
    w.write(json.dumps(me).encode()); w.close()

async def web(r, w):
    head = (await r.readuntil(b"\r\n\r\n")).decode(); low = head.lower(); host = low.split("host: ")[1].split("\r\n")[0]
    size = int(low.split("content-length: ")[1].split("\r\n")[0]) if "content-length: " in low else 0; body = (await r.readexactly(size)).decode()
    note("web", host, head.split("\r\n")[0], dict(urllib.parse.parse_qsl(body))); kind = "application/json"; status = "200 OK"
    if host == "discord.com":
        f = dict(urllib.parse.parse_qsl(body)); good = f.get("client_secret") == "s3cret" and f.get("code", "").startswith("code-") and f.get("code_verifier")
        out = json.dumps({"access_token": "good:" + f["code"][5:], "refresh_token": "r", "expires_in": 604800} if good else {"error": "invalid_client"}).encode(); status = status if good else "401 Unauthorized"
    else:
        b = io.BytesIO(); Image.new("RGB", (900, 500) if "attach" in head else (128, 128), (150, 70, 30)).save(b, "PNG"); out, kind = b.getvalue(), "image/png"
    w.write(f"HTTP/1.1 {status}\r\nContent-Type: {kind}\r\nContent-Length: {len(out)}\r\nConnection: close\r\n\r\n".encode() + out); await w.drain(); w.close()

async def main():
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); ctx.load_cert_chain(sys.argv[1])
    await asyncio.start_server(web, "127.0.0.1", 443, ssl=ctx); await asyncio.start_unix_server(orders, "/tmp/discord-orders")
    s = await asyncio.start_unix_server(client, os.environ["XDG_RUNTIME_DIR"] + "/discord-ipc-0"); await s.serve_forever()
asyncio.run(main())
