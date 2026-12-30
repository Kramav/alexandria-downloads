"""A pretend streaming site for the test "watch-stream". It has its own buttons, and writes down what it feels: film-site.py FILM LOG"""
import http.server
import sys
import urllib.parse

PAGE = """<title>Stream</title><style>#p{width:640px;height:360px;background:#000;position:relative}#p:fullscreen{width:100%;height:100%}video{width:100%;height:100%}
#c{position:absolute;inset:auto 0 0;height:90px;background:#c00;color:#fff;font:40px sans-serif;opacity:0}#p.on #c{opacity:1}</style>
<div id=p><video id=v src=/film.webm loop></video><div id=c>THE BUTTONS OF THE SITE <input id=q></div></div><script>
const say = x => fetch('/log?' + encodeURIComponent(x)); let t;
p.onmousemove = () => { say('mouse'); p.classList.add('on'); clearTimeout(t); t = setTimeout(() => p.classList.remove('on'), 2000) };
onkeydown = e => { say('key ' + e.key); if (e.target !== q && e.key === 'f') document.fullscreenElement ? document.exitFullscreen() : p.requestFullscreen(); if (e.key === 'p') v.play() };
v.onplay = () => say('play'); v.onpause = () => say('pause'); v.onseeked = () => say('seeked ' + Math.round(v.currentTime));
say('page ' + document.documentElement.getAttributeNames().length + ' ' + document.styleSheets.length + ' ' + getComputedStyle(document.documentElement).getPropertyValue('--n-line'));
</script>"""


class Site(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        kind, body = "text/html", PAGE.encode()
        if self.path.startswith("/log?"):
            with open(sys.argv[2], "a") as f:
                f.write(urllib.parse.unquote(self.path[5:]) + "\n")
            kind, body = "text/plain", b""
        elif self.path == "/film.webm":
            kind, body = "video/webm", open(sys.argv[1], "rb").read()
        part = self.headers.get("Range")
        at = int(part.split("=")[1].split("-")[0]) if part else 0
        self.send_response(206 if part else 200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body) - at))
        if part:
            self.send_header("Content-Range", f"bytes {at}-{len(body) - 1}/{len(body)}")
        self.end_headers()
        try:
            self.wfile.write(body[at:])
        except OSError:
            pass

    def log_message(self, *_):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", 80), Site).serve_forever()
