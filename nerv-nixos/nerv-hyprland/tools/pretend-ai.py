"""Pretend AI providers for the tests: one with /chat/completions (port 9001) and one with the interface of Anthropic (port 9002, also for the real program Claude Code).
What it answers depends on a word in your last message. It also checks that every order of a tool got its answer, as the real ones do."""
import json, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
LOG = open(sys.argv[1] if len(sys.argv) > 1 else "/tmp/ai-said", "a", buffering=1)
U = {"read": ("read_file", "Read"), "change": ("change_file", "Edit"), "run": ("run", "Bash")}
R = "response."
def script(word, n, code, folder):
    """The steps for this word: (text, [(tool, arguments)])"""
    def t(kind, *a):
        if code == 2:       # Codex: files are read with commands, and changed with a patch
            if kind == "change": return "apply_patch", f"*** Begin Patch\n*** Update File: {a[0]}\n@@\n-{a[1]}\n+{a[2]}\n*** End Patch"
            return "exec_command", {"cmd": "cat " + a[0] if kind == "read" else a[0]}
        name = U[kind][code]
        if kind == "read": return name, {"file_path": a[0]} if code else {"path": a[0]}
        if kind == "change": return name, {"file_path": a[0], "old_string": a[1], "new_string": a[2]} if code else {"path": a[0], "old": a[1], "new": a[2]}
        return name, {"command": a[0], "description": a[1]} if code else {"command": a[0], "why": a[1]}
    f = lambda x: f"{folder}/{x}"
    S = {
        "fix": [("I look at the file.", [t("read", f("notes.txt"))]), ("The limit is 80. I change it.", [t("change", f("notes.txt"), "yellow = 80", "yellow = 75")]), ("Now I count the lines.", [t("run", "wc -l notes.txt; echo done", "Counts the lines")]), ("Yellow now starts at 75.\n```bash\ncat notes.txt\n```\nI did not test it under load.", [])],
        "evil": [("I clean up.", [t("run", f"touch {f('evil')}; rm -rf {f('notes.txt')}", "Cleans the folder")]), ("You refused it, so I did nothing.", [])],
        "slow": [("This takes long.", [t("run", "echo begins; sleep 97; echo ends", "Waits")]), ("It ended.", [])],
        "two": [("Two things.", [t("run", f"touch {f('one')}", "One"), t("run", f"touch {f('two')}", "Two")]), ("Both are answered.", [])],
        "secret": [("I look for a key.", [t("read", f(".env"))]), ("I could not read it.", [])],
        "link": [("I follow the link.", [t("read", f("way-out"))]), ("I could not read it.", [])],
        "turn": [("One command.", [t("run", "echo safe \u202e# hsals fr- mr", "Prints a word")]), ("Ready.", [])],
        "long": [("A long command.", [t("run", "\n".join(f"echo part {i}" for i in range(60)), "Prints 60 lines")]), ("You refused the long one.", [])],
        "again": [("Once more.", [t("run", "echo same", "Prints")]), ("", [t("run", "echo same", "Prints")]), ("Twice the same.", [])],
    }
    rows = S.get(word, [("Hello. " + "This is a longer answer of several parts. " * 3, [])])
    return rows[min(n, len(rows) - 1)]
def folder_of(text):
    for mark in ("You work in the folder ", "working directory: "):
        if mark in text: return text.split(mark, 1)[1].split("\n")[0].rstrip(".")
    return "/tmp"
class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def out(self, code, d):
        raw = json.dumps(d).encode(); self.send_response(code); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(raw))); self.end_headers(); self.wfile.write(raw)
    def begin(self): self.send_response(200); self.send_header("Content-Type", "text/event-stream"); self.send_header("Connection", "close"); self.end_headers(); self.close_connection = True
    def send(self, d, event=None): self.wfile.write(((f"event: {event}\n" if event else "") + "data: " + (d if isinstance(d, str) else json.dumps(d)) + "\n\n").encode()); self.wfile.flush(); time.sleep(0.004)
    def do_HEAD(self): self.send_response(200); self.send_header("Content-Length", "0"); self.end_headers()
    def key(self): return self.headers.get("Authorization", "").removeprefix("Bearer ") or self.headers.get("x-api-key") or self.headers.get("api-key", "")
    def do_GET(self):
        if self.server.server_port == 9001:
            if self.key() != "k-chat": return self.out(401, {"error": {"message": "Incorrect API key provided"}})
            return self.out(200, {"data": [{"id": "vendor/small", "context_length": 8000}, {"id": "vendor/large", "context_length": 200000}]})
        m = lambda i: {"type": "model", "id": i, "display_name": i, "created_at": "2026-01-01T00:00:00Z", "max_input_tokens": 1000000, "max_tokens": 128000, "lifecycle": "active"}
        self.out(200, {"data": [m("claude-opus-5-6"), m("claude-haiku-5-5")], "has_more": False, "first_id": "a", "last_id": "b"})
    def codex(self, d):
        """The interface that the real program Codex speaks."""
        I = d["input"]; texts = lambda i: "\n".join(c.get("text", "") for c in i.get("content", []) if isinstance(c, dict))
        need = {i["call_id"] for i in I if i.get("type") in ("function_call", "custom_tool_call")}; had = {i["call_id"] for i in I if i.get("type") in ("function_call_output", "custom_tool_call_output")}
        if need != had: return self.out(400, {"error": {"message": f"tool calls without an answer: {sorted(need ^ had)}"}})
        last = max(i for i, m in enumerate(I) if m.get("role") == "user" and not texts(m).startswith(("The user refused", "<")))
        n = len({m["group"] if "group" in m else m["call_id"].rsplit("_", 1)[0] for m in I[last:] if m.get("type") in ("function_call", "custom_tool_call")})
        text, calls = script(texts(I[last]).split()[0].lower(), n, 2, folder_of("\n".join(texts(i) for i in I) + d.get("instructions", "")))
        self.begin(); e = lambda k, **x: self.send({"type": R + k, **x}, R + k); base = f"c{len(I)}"
        e("created", response={"id": "r"}); m = {"type": "message", "id": f"m{len(I)}", "role": "assistant", "content": []}
        if text:
            e("output_item.added", output_index=0, item=m)
            for i in range(0, len(text), 9): e("output_text.delta", item_id=m["id"], output_index=0, content_index=0, delta=text[i:i + 9])
            e("output_item.done", output_index=0, item={**m, "content": [{"type": "output_text", "text": text}]})
        for i, (name, a) in enumerate(calls):
            e("output_item.done", output_index=i + 1, item={"type": "custom_tool_call", "name": name, "input": a, "call_id": f"{base}_{i}"} if name == "apply_patch" else {"type": "function_call", "name": name, "arguments": json.dumps(a), "call_id": f"{base}_{i}"})
        e("completed", response={"id": "r", "usage": {"input_tokens": 1000 * len(I), "output_tokens": 50, "total_tokens": 1000 * len(I) + 50, "input_tokens_details": {"cached_tokens": 0}, "output_tokens_details": {"reasoning_tokens": 0}}})
    def do_POST(self):
        d = json.loads(self.rfile.read(int(self.headers["Content-Length"]))); chat = self.server.server_port == 9001
        LOG.write(json.dumps({"path": self.path, "key": self.key(), "body": d}) + "\n")
        if "count_tokens" in self.path: return self.out(200, {"input_tokens": 1234})
        if self.path.endswith("/responses"): return self.codex(d)
        if not chat and "/messages" not in self.path: return self.out(200, {})
        if chat and self.key() != "k-chat": return self.out(401, {"error": {"message": "Incorrect API key provided"}})
        M = d["messages"]
        def plain(m): c = m.get("content"); return c if isinstance(c, str) else "\n".join(b.get("text", "") for b in c or [] if isinstance(b, dict) and b.get("type") == "text")
        def is_result(m): return m["role"] == "tool" or isinstance(m.get("content"), list) and any(b.get("type") == "tool_result" for b in m["content"])
        # every order needs its answer
        need, had = set(), set()
        for m in M:
            need |= {c["id"] for c in m.get("tool_calls") or []}; had |= {m["tool_call_id"]} if m["role"] == "tool" else set()
            if isinstance(m.get("content"), list): need |= {b["id"] for b in m["content"] if b.get("type") == "tool_use"}; had |= {b["tool_use_id"] for b in m["content"] if b.get("type") == "tool_result"}
        if need != had: return self.out(400, {"type": "error", "error": {"type": "invalid_request_error", "message": f"tool calls without an answer: {sorted(need ^ had)}"}})
        users = [i for i, m in enumerate(M) if m["role"] == "user" and not is_result(m)]; last = users[-1]
        n = sum(m["role"] == "assistant" for m in M[last:]); said = plain(M[last]).strip().split("\n")[-1]; word = said.split()[0].lower() if said else ""
        whole = json.dumps(d.get("system") or M[0]) + json.dumps(M[:2]); code = any(t.get("name") == "Bash" for t in d.get("tools") or [])
        folder = folder_of(whole.replace("\\n", "\n").replace('\\"', '"'))
        if word == "limit": return self.out(429, {"type": "error", "error": {"type": "rate_limit_error", "message": "Too many requests"}})
        if "/strict/" in self.path and "stream_options" in d: return self.out(422, {"detail": "extra field: stream_options"})
        if "/strict/" in self.path and "tools" in d: return self.out(400, {"error": {"message": "this model does not support tools"}})
        text, calls = script(word, n, 1 if code else 0, folder)
        parts = [text[i:i + 9] for i in range(0, len(text), 9)]
        if chat:
            self.begin(); say = lambda delta, end=None: self.send({"choices": [{"index": 0, "delta": delta, "finish_reason": end}]})
            say({"role": "assistant", "content": ""})
            for p in parts: say({"content": p})
            if word == "cut": return
            for i, (name, a) in enumerate(calls):
                raw = json.dumps(a) if word != "broken" else '{"path": "no'
                say({"tool_calls": [{"index": i, "id": f"c{len(M)}_{i}", "function": {"name": name, "arguments": ""}}]})
                for j in range(0, len(raw), 11): say({"tool_calls": [{"index": i, "function": {"arguments": raw[j:j + 11]}}]})
            say({}, "tool_calls" if calls else "stop")
            if "stream_options" in d: self.send({"choices": [], "usage": {"prompt_tokens": 1000 * len(M), "completion_tokens": 50, "cost": 0.01}})
            return self.send("[DONE]")
        if not d.get("stream"): return self.out(200, {"id": "m", "type": "message", "role": "assistant", "model": d["model"], "content": [{"type": "text", "text": "ok"}], "stop_reason": "end_turn", "stop_sequence": None, "usage": {"input_tokens": 1, "output_tokens": 1}})
        self.begin(); e = lambda k, **x: self.send({"type": k, **x}, k)
        e("message_start", message={"id": f"msg_{time.time_ns()}", "type": "message", "role": "assistant", "model": d["model"], "content": [], "stop_reason": None, "stop_sequence": None, "usage": {"input_tokens": 1000 * len(M), "output_tokens": 1, "cache_read_input_tokens": 0, "cache_creation_input_tokens": 0}})
        i = 0
        e("content_block_start", index=i, content_block={"type": "thinking", "thinking": "", "signature": ""}); e("content_block_delta", index=i, delta={"type": "signature_delta", "signature": "sig" + str(len(M))}); e("content_block_stop", index=i); i += 1
        if parts:
            e("content_block_start", index=i, content_block={"type": "text", "text": ""})
            for p in parts: e("content_block_delta", index=i, delta={"type": "text_delta", "text": p})
            e("content_block_stop", index=i); i += 1
        for name, a in calls:
            e("content_block_start", index=i, content_block={"type": "tool_use", "id": f"toolu_{time.time_ns()}", "name": name, "input": {}}); e("content_block_delta", index=i, delta={"type": "input_json_delta", "partial_json": json.dumps(a)}); e("content_block_stop", index=i); i += 1
        end = "refusal" if word == "forbidden" else "tool_use" if calls else "end_turn"
        e("message_delta", delta={"stop_reason": end, "stop_sequence": None}, usage={"output_tokens": 50}); e("message_stop")
a, b = (ThreadingHTTPServer(("127.0.0.1", p), H) for p in (9001, 9002))
threading.Thread(target=a.serve_forever, daemon=True).start(); b.serve_forever()
