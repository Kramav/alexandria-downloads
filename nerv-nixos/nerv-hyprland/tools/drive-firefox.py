"""Runs inside the test machine as the user: small websites, and commands for an open Firefox through its test interface (Marionette).

drive-firefox.py sites      small websites on the ports 80 and 443
drive-firefox.py CODE       run this JavaScript in the browser window, print the result as JSON
"""
import http.server
import json
import os
import socket
import ssl
import subprocess
import sys
import threading


class Site(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        title = self.path.strip("/").replace("_", " ") or "Front page"
        self.send_response(200)
        self.send_header("Content-Type", "text/html")
        self.end_headers()
        self.wfile.write((f"<title>{title}</title><body style='font:20px serif;margin:60px 20%'><h1>{title}</h1>" + "<p>The site keeps its own colors.</p>" * 14).encode())

    def log_message(self, *_):
        pass


def sites():
    os.chdir(os.environ["HOME"])
    subprocess.run("openssl req -x509 -newkey rsa:2048 -nodes -keyout k -out c -days 2 -subj /CN=other.example", shell=True, check=True)
    safe = http.server.ThreadingHTTPServer(("127.0.0.1", 443), Site)
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain("c", "k")
    safe.socket = context.wrap_socket(safe.socket, server_side=True)
    threading.Thread(target=safe.serve_forever, daemon=True).start()
    http.server.ThreadingHTTPServer(("127.0.0.1", 80), Site).serve_forever()


def drive(code):
    link = socket.create_connection(("127.0.0.1", 2828), timeout=20)
    stream = link.makefile("rb")

    def get():
        size = b""
        while (c := stream.read(1)) != b":":
            size += c
        return json.loads(stream.read(int(size)))

    def send(number, name, values):
        text = json.dumps([0, number, name, values]).encode()
        link.sendall(str(len(text)).encode() + b":" + text)
        answer = get()
        if answer[2]:
            sys.exit(answer[2]["message"][:800])
        return answer[3]

    get()
    send(1, "WebDriver:NewSession", {})
    send(2, "Marionette:SetContext", {"value": "chrome"})
    # Always the window in front, so a private window is reached too.
    code = "return (async () => { const win = Services.wm.getMostRecentWindow('navigator:browser'), { gBrowser, document, gURLBar } = win; " + code + " })()"
    print(json.dumps(send(3, "WebDriver:ExecuteScript", {"script": code, "args": []})["value"], ensure_ascii=False))
    send(4, "WebDriver:DeleteSession", {})


sites() if sys.argv[1] == "sites" else drive(sys.argv[1])
