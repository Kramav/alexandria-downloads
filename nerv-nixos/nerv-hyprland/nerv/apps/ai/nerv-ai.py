"""The helper behind the AI window of NERV. It talks to the provider that you choose, and it does nothing on your computer without your key press.

nerv-ai add              add a provider (cloud or a program on this computer) and save its key in the password store
nerv-ai list             your providers and models
nerv-ai remove NAME      delete a provider and its key
nerv-ai here             open the window with a new talk in this folder
nerv-ai forget           delete all saved talks of this window
nerv-ai link             used by the window
"""
import asyncio
import difflib
import getpass
import ipaddress
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import time
import urllib.parse

HOME = os.path.expanduser("~")
BOOK = (os.environ.get("XDG_CONFIG_HOME") or HOME + "/.config") + "/nerv/ai.json"            # names, addresses and models. Never a key.
KEPT = (os.environ.get("XDG_STATE_HOME") or HOME + "/.local/state") + "/nerv/ai"             # the talks
DOOR = (os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") + "/nerv-ai"
# A key in the environment is for the choice Anthropic only. Claude Code would prefer it to your plan and bill each use, so nothing that this program starts sees it.
SPARE = {to: v for to, name in (("api_key", "ANTHROPIC_API_KEY"), ("auth_token", "ANTHROPIC_AUTH_TOKEN")) if (v := os.environ.pop(name, ""))}


PROGRAMS = {"claude-code": "claude", "codex": "codex"}      # they keep the talk themselves and bring their own tools


def wide(folder):
    """Your home folder, or one above it: too much to be read without a question."""
    return (os.path.realpath(HOME) + "/").startswith(folder.rstrip("/") + "/")


# kind chat: the interface /chat/completions, which almost every provider has. usage False: the provider does not document stream_options.
KNOWN = [
    ("Anthropic (Claude)", "anthropic", "", {}),
    ("OpenAI", "chat", "https://api.openai.com/v1", {}),
    ("Google Gemini", "chat", "https://generativelanguage.googleapis.com/v1beta/openai", {}),
    ("Mistral", "chat", "https://api.mistral.ai/v1", {"usage": False}),
    ("Groq", "chat", "https://api.groq.com/openai/v1", {}),
    ("OpenRouter (many providers with one key)", "chat", "https://openrouter.ai/api/v1", {}),
    ("DeepSeek", "chat", "https://api.deepseek.com", {}),
    ("xAI (Grok)", "chat", "https://api.grok.com/v1", {}),
    ("Together AI", "chat", "https://api.together.ai/v1", {}),
    ("Microsoft Azure OpenAI", "chat", "https://{YOUR-RESOURCE-NAME}.openai.azure.com/openai/v1", {"header": "api-key"}),
    ("Amazon Bedrock", "chat", "https://bedrock-mantle.{REGION, for example us-east-1}.api.aws/v1", {}),
    ("Ollama, on this computer", "chat", "http://localhost:11434/v1", {"free": True}),
    ("Claude Code (the program claude, with its own sign-in)", "claude-code", "", {"free": True}),
    ("Codex (the program codex, with its own sign-in)", "codex", "", {"free": True}),
    ("Another address with /chat/completions", "chat", "{ADDRESS, for example https://ai.example.com/v1}", {}),
]
RULES = """You help the user inside a window of their Linux desktop (NixOS). You work in the folder {folder}.
Your tools read files, change files and run commands. The user sees each change and each command before it happens and may refuse it.
If the user refuses something, do not try the same thing in another way. Ask what they prefer.
A command has no terminal: it cannot ask questions. If it needs administrator rights, start it with pkexec; the computer then asks the user for the password.
Say plainly what you did, what you did not test, and what failed. The window shows plain text: write short paragraphs, and use Markdown only for code."""
TOOLS = [
    ("read_file", "Read a text file. Returns at most 2000 lines from line `start`.", {"path": ("string", "Path, relative to the folder or absolute"), "start": ("integer", "First line, from 1")}, ["path"]),
    ("list_files", "List the files and folders in a folder.", {"path": ("string", "Path of the folder")}, ["path"]),
    ("search", "Search text files below a folder for a regular expression.", {"pattern": ("string", "Regular expression"), "path": ("string", "Folder or file")}, ["pattern", "path"]),
    ("change_file", "Replace `old` with `new` in a file. `old` must occur exactly once. To create a new file, give an empty `old`.", {"path": ("string", "Path of the file"), "old": ("string", "The exact text that is there now, or empty for a new file"), "new": ("string", "The text that takes its place")}, ["path", "old", "new"]),
    ("run", "Run a command with bash in the folder of the talk. Returns the output and the exit code.", {"command": ("string", "The command"), "why": ("string", "One short sentence for the user: what it changes")}, ["command", "why"]),
]
# These models can decline a request and let another one answer (docs of Anthropic, 2026-12).
SECOND = ("claude-fable-5-2", "claude-fable-5-1", "claude-opus-5-6", "claude-opus-5-5", "claude-opus-5", "claude-sonnet-5-6", "claude-sonnet-5-5")
LONG = 30000


class Trouble(Exception):
    """Something that the user must read."""


def load(path, other):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return other


def store(path, data):
    os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
    with open(os.open(path + ".new", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        json.dump(data, f)
    os.replace(path + ".new", path)


def key_of(name):
    try:
        return subprocess.run(["secret-tool", "lookup", "service", "nerv-ai", "partner", name], capture_output=True, text=True, timeout=60).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def near(url):
    """Is this address on this computer or in the home network?"""
    host = urllib.parse.urlsplit(url).hostname or ""
    try:
        return ipaddress.ip_address(host).is_private
    except ValueError:
        return host == "localhost" or host.endswith((".local", ".lan", ".home.arpa"))


def seen(text):
    """Letters that are invisible or turn the direction of writing could hide a part of a command. Show them."""
    return re.sub(r"[\x00-\x08\x0b-\x1f\x7f-\x9f\u00ad\u061c\u180e\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff\U000e0000-\U000e007f]", lambda m: f"<U+{ord(m[0]):04X}>", text)


def cut(text, most=LONG):
    return text if len(text) <= most else text[:most // 2] + f"\n[... {len(text) - most} letters left out ...]\n" + text[-most // 2:]


def difference(old, new):
    a, b = old.splitlines(), new.splitlines()
    rows = [r for r in difflib.unified_diff(a, b, lineterm="", n=1)][2:]
    rows = [r for r in rows if not r.startswith("@@")]
    return rows, sum(r[0] == "+" for r in rows), sum(r[0] == "-" for r in rows)


# ---------- the providers ----------
class Partner:
    def __init__(self, row):
        self.row, self.name, self.kind, self.base = row, row["name"], row["kind"], row.get("base", "").rstrip("/")
        if self.kind == "chat" and not self.base.startswith("https://") and not near(self.base):
            raise Trouble("This address has no https. Your key and your text would be readable on the way.")

    def head(self):
        key = "" if self.row.get("free") else key_of(self.name)
        if not key and not self.row.get("free"):
            raise Trouble(f"The key of {self.name} is not in the password store. Run: nerv-ai add")
        return {} if not key else {"api-key": key} if self.row.get("header") == "api-key" else {"Authorization": "Bearer " + key}

    def claude(self):
        import anthropic
        key = key_of(self.name)
        # Without a key, the library takes the sign-in of "ant auth login".
        return anthropic.AsyncAnthropic(**({"api_key": key} if key else SPARE), **({"base_url": self.base} if self.base else {}))

    async def models(self):
        """[(name, size of the memory in tokens or 0)]"""
        if self.kind == "claude-code":
            return [("default", 0), ("opus", 0), ("sonnet", 0), ("haiku", 0)]
        if self.kind == "codex":
            async with Codex(HOME) as c:
                return [("default", 0)] + [(m["model"], 0) for m in (await c.ask("model/list", {}))["data"] if not m["hidden"]]
        if self.kind == "anthropic":
            async with self.claude() as c:
                return [(m.id, m.max_input_tokens or 0) async for m in c.models.list(limit=100)]
        import httpx2
        async with httpx2.AsyncClient(timeout=20) as c:
            r = await c.get(self.base + "/models", headers=self.head())
            if r.status_code != 200:
                raise Trouble(f"{self.name} answered {r.status_code} to the question for its models: {r.text[:200]}")
            d = r.json()
        rows = d.get("data", []) if isinstance(d, dict) else d
        return [(str(m["id"]).removeprefix("models/"), next((int(m[k]) for k in ("context_length", "context_window", "max_context_length", "max_model_len") if isinstance(m.get(k), (int, float))), 0)) for m in rows if isinstance(m, dict) and m.get("id")]

    async def chat(self, talk, grow):
        """One answer over /chat/completions. Returns (text, calls)."""
        import httpx2
        body = {"model": talk.d["model"], "messages": [{"role": "system", "content": talk.d["rules"]}] + talk.d["history"], "stream": True}
        if self.row.get("tools", True):
            body["tools"] = [{"type": "function", "function": {"name": n, "description": about, "parameters": schema(fields, must)}} for n, about, fields, must in TOOLS]
        if self.row.get("usage", True):
            body["stream_options"] = {"include_usage": True}
        async with httpx2.AsyncClient(timeout=httpx2.Timeout(600, connect=20)) as c:
            async with c.stream("POST", self.base + "/chat/completions", json=body, headers=self.head()) as r:
                if r.status_code != 200:
                    said = (await r.aread()).decode(errors="replace")
                    # An older or smaller provider may not know one of the two additions. Leave it out, and remember that.
                    if r.status_code in (400, 422):
                        for part, sign in (("usage", "stream_options"), ("tools", "tool")):
                            if self.row.get(part, True) and sign in said:
                                self.row[part] = False
                                if part == "tools":
                                    talk.add("note", text="This model cannot use tools. It can only talk.")
                                return await self.chat(talk, grow)
                    raise Trouble(f"{self.name} answered {r.status_code}: {reason(said)}")
                text, calls, end, usage = "", {}, None, None
                async for line in r.aiter_lines():
                    if not line.startswith("data:") or line[5:].strip() in ("", "[DONE]"):
                        continue
                    d = json.loads(line[5:])
                    if d.get("error"):
                        raise Trouble(f"{self.name}: {reason(json.dumps(d))}")
                    usage = d.get("usage") or usage
                    for ch in d.get("choices") or []:
                        delta, end = ch.get("delta") or {}, ch.get("finish_reason") or end
                        if isinstance(delta.get("content"), str) and delta["content"]:
                            text += delta["content"]
                            grow(delta["content"])
                        for i, t in enumerate(delta.get("tool_calls") or []):
                            c1, f = calls.setdefault(t.get("index", i), {"id": "", "name": "", "arguments": ""}), t.get("function") or {}
                            c1["id"] = t.get("id") or c1["id"]
                            c1["name"] = f.get("name") or c1["name"]
                            c1["arguments"] += f.get("arguments") or ""
                            if t.get("extra_content"):      # Gemini wants its mark back
                                c1["extra"] = t["extra_content"]
        if usage:
            talk.used(usage.get("prompt_tokens") or 0, usage.get("completion_tokens") or 0, usage.get("cost"))
        if end is None:
            raise Trouble("The answer stopped in the middle. Write to it again.")
        rows = [c for _, c in sorted(calls.items())] if end != "length" else []
        for n, c1 in enumerate(rows):
            c1["id"] = c1["id"] or f"call_{int(time.time() * 1000)}_{n}"
        m = {"role": "assistant", "content": text or None}
        if rows:
            m["tool_calls"] = [{"id": c["id"], "type": "function", "function": {"name": c["name"], "arguments": c["arguments"] or "{}"}, **({"extra_content": c["extra"]} if "extra" in c else {})} for c in rows]
        if text or rows:
            talk.d["history"].append(m)
        if end == "length":
            raise Trouble("The answer was too long for this model and was cut.")
        if end == "content_filter":
            raise Trouble(f"{self.name} stopped the answer with its content filter.")
        return [(c["id"], c["name"], c["arguments"] or "{}") for c in rows]

    async def anthropic(self, talk, grow):
        import anthropic
        model, own = talk.d["model"], not self.base
        more = {"betas": ["server-side-fallback-2026-07-01"], "fallbacks": "default"} if own and model in SECOND else {}
        tools = [{"name": n, "description": about, "input_schema": schema(fields, must), **({"eager_input_streaming": True} if own else {})} for n, about, fields, must in TOOLS]
        try:
            async with self.claude() as c:
                for again in range(3):
                    try:
                        async with c.beta.messages.stream(model=model, max_tokens=64000, system=talk.d["rules"], tools=tools, messages=talk.d["history"], cache_control={"type": "ephemeral"}, **more) as s:
                            async for e in s:
                                if e.type == "text":
                                    grow(e.text)
                            m = await s.get_final_message()
                        break
                    except ValueError:      # JSON of a tool that nobody can read: ask once more
                        if again == 2:
                            raise Trouble("The model sent a broken order three times.") from None
        except anthropic.AuthenticationError:
            raise Trouble("Anthropic does not accept the key. Run: nerv-ai add") from None
        except anthropic.APIStatusError as e:
            raise Trouble(f"Anthropic answered {e.status_code}: {e.message[:400]}") from None
        except anthropic.APIConnectionError:
            raise Trouble("No connection to Anthropic.") from None
        except anthropic.AnthropicError as e:
            raise Trouble(str(e)[:400]) from None
        u = m.usage
        talk.used(u.input_tokens + (u.cache_read_input_tokens or 0) + (u.cache_creation_input_tokens or 0), u.output_tokens, None)
        if m.stop_reason == "refusal":
            raise Trouble("The model refused this request." + (f" {m.stop_details.explanation}" if m.stop_details and m.stop_details.explanation else ""))
        if m.stop_reason not in ("end_turn", "tool_use", "stop_sequence", "pause_turn"):
            raise Trouble("The answer was too long and was cut." if m.stop_reason == "max_tokens" else f"The answer ended early: {m.stop_reason}")
        talk.d["history"].append({"role": "assistant", "content": [b.to_dict() for b in m.content]})
        if m.stop_reason == "pause_turn":
            return await self.anthropic(talk, grow)
        return [(b.id, b.name, b.input) for b in m.content if b.type == "tool_use"] if m.stop_reason == "tool_use" else []


def schema(fields, must):
    return {"type": "object", "properties": {k: {"type": t, "description": d} for k, (t, d) in fields.items()}, "required": must, "additionalProperties": False}


def reason(said):
    try:
        d = json.loads(said)
        d = d[0] if isinstance(d, list) else d
        e = d.get("error", d)
        return str(e.get("message") or e)[:400] if isinstance(e, dict) else str(e)[:400]
    except (ValueError, AttributeError, IndexError):
        return said[:300]


class Codex:
    """The unchanged program codex, driven through its own "app-server": one line of JSON for each message."""
    def __init__(self, folder):
        self.folder, self.n, self.hear, self.proc = folder, 0, None, None

    async def __aenter__(self):
        tool = shutil.which("codex")
        if not tool:
            raise Trouble("The program codex is not on this computer. The README says how to add it.")
        # As with Claude Code: a forgotten key must not be billed in place of your plan.
        env = {k: v for k, v in os.environ.items() if k not in ("OPENAI_API_KEY", "CODEX_API_KEY")}
        self.proc = await asyncio.create_subprocess_exec(tool, "app-server", cwd=self.folder, env=env, stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.DEVNULL, limit=64_000_000, start_new_session=True)
        try:
            await self.ask("initialize", {"clientInfo": {"name": "nerv", "title": "NERV AI window", "version": "1"}})
            self.send(method="initialized", params={})
            who = await self.ask("account/read", {})
            if who.get("requiresOpenaiAuth") and not who.get("account"):
                raise Trouble("Codex is not signed in. Run this once in a terminal: codex login")
        except BaseException:
            await self.__aexit__()
            raise
        return self

    async def __aexit__(self, *_):
        try:
            self.proc.stdin.close()      # it then ends its own commands
            await asyncio.wait_for(self.proc.wait(), 3)
        except (asyncio.TimeoutError, OSError):
            pass
        try:
            os.killpg(self.proc.pid, signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            pass

    def send(self, **k):
        self.proc.stdin.write((json.dumps(k) + "\n").encode())

    async def read(self):
        while line := await self.proc.stdout.readline():
            try:
                return json.loads(line)
            except ValueError:
                pass
        raise Trouble("codex ended without a word. Try it in a terminal: codex")

    async def ask(self, method, params):
        self.n += 1
        self.send(id=self.n, method=method, params=params)
        while True:
            m = await self.read()
            if m.get("id") == self.n and "method" not in m:
                if "error" in m:
                    raise Trouble("codex: " + str(m["error"].get("message"))[:500])
                return m["result"]
            if self.hear:
                await self.hear(m)


# ---------- one talk ----------
class Talk:
    def __init__(self, desk, d):
        self.desk, self.d, self.job, self.answer, self.ask, self.proc = desk, d, None, None, None, None
        self.state = "idle"         # idle, works, asks
        self.always = set()         # what you allowed for this talk. Never saved.

    @property
    def id(self):
        return self.d["id"]

    def tell(self, **k):
        self.desk.tell(talk=self.id, **k)

    def turn(self, state):
        self.state = state
        self.desk.rows()

    def add(self, kind, **k):
        item = {"n": len(self.d["items"]), "kind": kind, **k}
        self.d["items"].append(item)
        self.tell(t="item", item=item)
        return item

    def change(self, item, **k):
        item.update(k)
        self.tell(t="item", item=item)

    def grow(self, more):
        last = self.d["items"][-1] if self.d["items"] else None
        if last and last["kind"] == "say" and not last.get("done"):
            last["text"] += more
            self.tell(t="grow", n=last["n"], text=more)
        else:
            self.add("say", text=more)

    def done(self):
        if self.d["items"] and self.d["items"][-1]["kind"] == "say":
            self.d["items"][-1]["done"] = True

    def facts(self):
        self.tell(t="facts", facts=self.d["facts"], seconds=self.d["seconds"], since=self.since if self.state != "idle" else 0)

    def used(self, sent, got, cost):
        f = self.d["facts"]
        f["memory"], f["sent"], f["got"] = sent + got, f["sent"] + sent, f["got"] + got
        if isinstance(cost, (int, float)):
            f["cost"] = (f["cost"] or 0) + cost
        self.facts()

    def save(self):
        store(f"{KEPT}/{self.id}.json", self.d)

    since = 0

    # --- work ---
    def start(self, text):
        self.done()
        self.add("user", text=text, time=time.strftime("%H:%M"))
        if not self.d["title"]:
            self.d["title"] = re.sub(r"\s+", " ", text)[:60]
        self.since = time.time()
        self.turn("works")
        self.facts()
        self.job = asyncio.create_task(self.work(text))

    async def work(self, text):
        try:
            p = self.desk.partner(self.d["partner"])
            if p.kind == "claude-code":
                await self.code(p, text)
            elif p.kind == "codex":
                await self.codex(p, text)
            else:
                self.d["history"].append({"role": "user", "content": text})
                for _ in range(100):
                    calls = await (p.anthropic if p.kind == "anthropic" else p.chat)(self, self.grow)
                    self.done()
                    if not calls:
                        break
                    try:
                        await self.orders(p, calls)
                    finally:
                        self.save()
                else:
                    self.add("note", text="100 steps in one go. Write to it, if it shall go on.")
        except asyncio.CancelledError:
            self.add("note", text="You stopped it.")
        except Trouble as e:
            self.add("error", text=str(e))
        except Exception as e:      # the window must say what happened, whatever it is
            self.add("error", text=f"{type(e).__name__}: {e}"[:500])
        finally:
            self.done()
            self.kill()
            self.d["seconds"] += time.time() - self.since
            self.ask = None
            self.save()
            self.facts()
            self.turn("idle")
            self.desk.call(self, "The AI window is finished")

    async def orders(self, p, calls):
        """Run the tools. Every call gets an answer, also after a stop: without one, the provider refuses the talk later."""
        results, stop = [], None
        for key, name, raw in calls:
            bad = True
            if stop:
                out = "The user stopped the work."
            else:
                try:
                    args = self.check(name, raw)
                    out, bad = await self.tool(name, args)
                except Trouble as e:
                    out = str(e)
                except asyncio.CancelledError as e:
                    out, stop = "The user stopped the work.", e
            results.append((key, out, bad))
        if p.kind == "anthropic":
            self.d["history"].append({"role": "user", "content": [{"type": "tool_result", "tool_use_id": k, "content": o or "(nothing)", "is_error": b} for k, o, b in results]})
        else:
            self.d["history"] += [{"role": "tool", "tool_call_id": k, "content": o or "(nothing)"} for k, o, b in results]
        if stop:
            raise stop

    def check(self, name, raw):
        row = next((t for t in TOOLS if t[0] == name), None)
        if not row:
            raise Trouble(f"There is no tool {name}.")
        if isinstance(raw, str):
            try:
                raw = json.loads(raw)
            except ValueError:
                raise Trouble(json.dumps({"INVALID_JSON": raw[:2000]})) from None
        kinds = {"string": str, "integer": int}
        if not isinstance(raw, dict) or [k for k in row[3] if k not in raw] or [k for k, v in raw.items() if k not in row[2] or not isinstance(v, kinds[row[2][k][0]])]:
            raise Trouble("These fields do not fit the tool: " + json.dumps(raw)[:2000])
        return raw

    def place(self, path):
        """(the true path, may it be read without a question?). Only below the folder of the talk, no hidden files, and never your whole home folder."""
        folder = os.path.realpath(self.d["folder"])
        true = os.path.realpath(os.path.join(folder, os.path.expanduser(path)))
        inside = true == folder or true.startswith(folder.rstrip("/") + "/")
        hidden = any(x.startswith(".") for x in os.path.relpath(true, folder).split("/")) and true != folder
        return true, inside and not hidden and not wide(folder)

    async def allow(self, what, title, text, note, rows=None, may=""):
        """The red band. may: the name of the permission for "always", or empty."""
        if may and may in self.always:
            return
        self.ask = {"what": what, "title": title, "text": seen(text), "note": note, "rows": [seen(r) for r in rows or []], "always": bool(may)}
        self.answer = asyncio.get_running_loop().create_future()
        self.turn("asks")
        self.tell(t="ask", ask=self.ask)
        self.desk.call(self, "The AI window waits for you")
        try:
            said, why = await self.answer
        finally:
            self.ask, self.answer = None, None
            self.tell(t="ask", ask=None)
        self.turn("works")
        if said == "always" and may:
            self.always.add(may)
        elif said not in ("once", "always"):
            raise Trouble("The user refused this." + (f" They say: {why}" if why else ""))

    def touch(self, path, how):
        f = self.d["facts"]["files"]
        name = os.path.relpath(path, os.path.realpath(self.d["folder"]))
        name = path if name.startswith("..") else name
        if f.get(name) != "changed":
            f[name] = how
        self.facts()
        return name

    async def tool(self, name, a):
        """(answer, is it an error?)"""
        if name == "run":
            item = self.add("step", verb="RUN", what=seen(a["command"]), right="")
            root = re.search(r"\b(pkexec|sudo|run0|doas)\b", a["command"])
            try:
                await self.allow("run", "IT ASKS TO RUN THIS", a["command"], (seen(a["why"])[:200].rstrip(". ") + ". " if a["why"].strip() else "") + ("It asks for your password." if root else f"It runs as you, in {self.d['folder']}."), may="run " + a["command"])
            except Trouble:
                self.change(item, right="refused", bad=True)
                raise
            self.d["facts"]["commands"] += 1
            return await self.run(item, a["command"])
        path, free = self.place(a["path"])
        verb = {"read_file": "READ", "list_files": "LIST", "search": "SEARCH", "change_file": "CHANGE"}[name]
        item = self.add("step", verb=verb, what=(seen(a["pattern"])[:80] + "   " if name == "search" else "") + seen(os.path.relpath(path, os.path.realpath(self.d["folder"])) if free else path), right="")
        try:
            if name == "change_file":
                out = await self.write(item, path, free, a)
            else:
                if not free:
                    await self.allow("read", "IT ASKS TO READ THIS", path, f"It is hidden or outside of the folder of this talk. What it reads goes to {self.d['partner']}.", may="read " + path)
                out = await asyncio.to_thread(look, name, path, a)
                if name == "read_file":
                    self.touch(path, "read")
                self.change(item, right=out[1])
                out = out[0]
            return out, False
        except OSError as e:
            self.change(item, right="failed", bad=True)
            raise Trouble(f"{e.strerror}: {path}") from None
        except Trouble as e:
            self.change(item, right="refused" if "refused" in str(e) else "failed", bad=True)
            raise

    async def write(self, item, path, free, a):
        there = os.path.exists(path)
        if a["old"] == "" and there and os.path.getsize(path):
            raise Trouble("This file exists. Give the text in `old` that you want to replace.")
        before = ""
        if there:
            with open(path, encoding="utf-8", newline="") as f:
                try:
                    before = f.read()
                except UnicodeDecodeError:
                    raise Trouble("This is not a text file.") from None
        if a["old"] and before.count(a["old"]) != 1:
            raise Trouble(f"The text in `old` occurs {before.count(a['old'])} times. It must occur exactly once.")
        after = before.replace(a["old"], a["new"], 1) if a["old"] else a["new"]
        rows, more, less = difference(before, after)
        self.change(item, right=f"+{more}  -{less}", rows=[seen(r) for r in rows[:14]], left=max(0, len(rows) - 14))
        await self.allow("change", "IT ASKS TO CHANGE THIS FILE" if there else "IT ASKS TO MAKE THIS FILE", path, f"Lines: {more} new, {less} gone." + ("" if free else " It is hidden or outside of the folder of this talk."), rows, "change" if free else "")
        with open(path, encoding="utf-8", newline="") if there else open(os.devnull) as f:
            if there and f.read() != before:
                raise Trouble("The file changed while the user read the question. Read it again.")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(after)
        self.d["facts"]["more"] += more
        self.d["facts"]["less"] += less
        self.touch(path, "changed")
        return "Done."

    async def run(self, item, command):
        begin, out = time.time(), b""
        self.change(item, right="runs")
        self.proc = await asyncio.create_subprocess_exec("bash", "-c", command, cwd=self.d["folder"], stdin=asyncio.subprocess.DEVNULL, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT, start_new_session=True)
        late = False
        try:
            while True:
                try:
                    got = await asyncio.wait_for(self.proc.stdout.read(65536), max(1, begin + 1800 - time.time()))
                except asyncio.TimeoutError:
                    late = True
                    break
                if not got:
                    break
                out = (out + got)[-2_000_000:]
                self.change(item, out=seen(re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", out[-4000:].decode(errors="replace"))).splitlines()[-6:])
            if not late:
                await self.proc.wait()
        except asyncio.CancelledError:
            self.change(item, right="stopped", bad=True)
            raise
        finally:
            code = self.proc.returncode
            self.kill()
        self.change(item, right=f"{time.time() - begin:.0f} s" + ("" if code == 0 else "  too long" if late else f"  error {code}"), bad=code != 0)
        return cut(re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", out.decode(errors="replace"))) + f"\n[{'ended after 30 minutes' if late else f'exit code {code}'}]", code != 0

    def kill(self):
        """The command and all that it started."""
        if self.proc:
            try:
                os.killpg(self.proc.pid, signal.SIGTERM)
            except (ProcessLookupError, PermissionError):
                pass
            self.proc = None

    # --- Claude Code: the unchanged program, driven through its own library ---
    async def code(self, p, text):
        from claude_agent_sdk import AssistantMessage, ClaudeAgentOptions, ClaudeSDKClient, ClaudeSDKError, HookMatcher, PermissionResultAllow, PermissionResultDeny, ResultMessage, StreamEvent, SystemMessage, TextBlock, ToolResultBlock, ToolUseBlock, UserMessage
        tool = shutil.which("claude")
        if not tool:
            raise Trouble("The program claude is not on this computer. The README says how to add it.")
        steps, whole = {}, set()

        async def may(name, a, ctx):
            path = str(a.get("file_path") or a.get("notebook_path") or a.get("path") or "")
            try:
                if name == "Bash":
                    root = re.search(r"\b(pkexec|sudo|run0|doas)\b", str(a.get("command")))
                    await self.allow("run", "IT ASKS TO RUN THIS", str(a.get("command")), (seen(str(a.get("description") or ""))[:200].rstrip(". ") + ". ").lstrip(". ") + ("It needs administrator rights." if root else f"It runs as you, in {self.d['folder']}."), may="run " + str(a.get("command")))
                elif name in ("Edit", "Write", "MultiEdit", "NotebookEdit"):
                    rows, more, less = self.edits(a, path)
                    await self.allow("change", "IT ASKS TO CHANGE THIS FILE", path, f"Lines: {more} new, {less} gone.", rows, "change" if self.place(path)[1] else "")
                elif name in ("Read", "Glob", "Grep", "LS"):
                    path = self.place(path or ".")[0]
                    await self.allow("read", "IT ASKS TO READ THIS", path, f"It is hidden, in your home folder, or outside of the folder of this talk. What it reads goes to {self.d['partner']}.", may="read " + path)
                else:
                    await self.allow("tool", f"IT ASKS TO USE {name.upper()[:40]}", json.dumps(a, indent=1, ensure_ascii=False), "A tool of Claude Code.", may="tool " + name + json.dumps(a))
            except Trouble as e:
                return PermissionResultDeny(message=str(e))
            return PermissionResultAllow()

        async def rules(d, key, ctx):
            """Claude Code reads and runs some things without a question. Here the rules are the same for every partner."""
            name, a = d.get("tool_name", ""), d.get("tool_input") or {}
            free = name in ("TodoWrite", "Skill", "ToolSearch") or name.startswith("Task") or name in ("Read", "Glob", "Grep", "LS") and self.place(str(a.get("file_path") or a.get("path") or "."))[1]
            return {} if free else {"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "ask", "permissionDecisionReason": "The AI window of NERV asks the user."}}

        def errors(line):
            self.last = line[:300]
        self.last = ""
        # Settings of the folder are not loaded: with them, a foreign folder could allow its own commands. Its CLAUDE.md is in the rules.
        o = ClaudeAgentOptions(cwd=self.d["folder"], cli_path=tool, can_use_tool=may, permission_mode="default", setting_sources=["user"], strict_mcp_config=True, include_partial_messages=True, resume=self.d.get("session"),
                               disallowed_tools=["AskUserQuestion"], hooks={"PreToolUse": [HookMatcher(hooks=[rules])]}, model=None if self.d["model"] == "default" else self.d["model"], system_prompt={"type": "preset", "preset": "claude_code", "append": self.d.get("local", "")}, stderr=errors)
        try:
            async with ClaudeSDKClient(o) as c:
                await c.query(text)
                try:
                    async for m in c.receive_response():
                        if isinstance(m, SystemMessage) and m.subtype == "init":
                            self.d["session"] = m.data.get("session_id") or self.d.get("session")
                            self.d["facts"]["model"] = m.data.get("model") or ""
                            self.facts()
                        elif isinstance(m, StreamEvent) and not m.parent_tool_use_id:
                            d = m.event.get("delta") or {}
                            if d.get("type") == "text_delta":
                                self.grow(d.get("text", ""))
                                whole.add("text")
                            elif m.event.get("type") == "content_block_stop":
                                self.done()
                        elif isinstance(m, AssistantMessage) and not m.parent_tool_use_id:
                            for b in m.content:
                                if isinstance(b, TextBlock) and "text" not in whole:
                                    self.done()
                                    self.grow(b.text)
                                    self.done()
                                elif isinstance(b, ToolUseBlock):
                                    steps[b.id] = (self.step(b.name, b.input), b.name, b.input, time.time())
                            whole.discard("text")
                        elif isinstance(m, UserMessage) and isinstance(m.content, list):
                            for b in m.content:
                                if isinstance(b, ToolResultBlock) and b.tool_use_id in steps:
                                    self.result(*steps.pop(b.tool_use_id), b)
                        elif isinstance(m, ResultMessage):
                            self.d["session"] = m.session_id
                            u = m.usage or {}
                            if m.total_cost_usd is not None:      # the sum of the whole session, not of this answer
                                self.d["facts"]["cost"] = self.d.get("paid", 0) + m.total_cost_usd
                                self.d["facts"]["estimate"] = True       # with a plan, this number is no bill
                            self.d["facts"]["sent"] += sum(u.get(k) or 0 for k in ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"))
                            self.d["facts"]["got"] += u.get("output_tokens") or 0
                            if m.is_error:
                                self.add("error", text=(m.result or "; ".join(m.errors or []) or m.subtype)[:500])
                    try:
                        use = await asyncio.wait_for(c.get_context_usage(), 10)
                        self.d["facts"].update(memory=use["totalTokens"], limit=use["maxTokens"])
                    except Exception:      # an older claude does not know this question
                        pass
                except asyncio.CancelledError:
                    await asyncio.shield(asyncio.wait_for(c.interrupt(), 5))
                    raise
        except asyncio.CancelledError:
            for item, *_ in steps.values():
                self.change(item, right="stopped", bad=True)
            raise
        except ClaudeSDKError as e:
            raise Trouble(f"claude: {self.last or e}"[:500]) from None

    # --- Codex ---
    def reads(self, command, folder):
        """Codex reads files with commands. This knows a few programs that can do nothing but read, with plain names of files.
        None: not such a command. Else the places it reads that need a question: [] = none, all lie open in the folder of the talk."""
        if re.search(r"[^\w ./,=+:@%'\"-]", command):          # a second command, a pattern, or something that the shell fills in
            return None
        try:
            words = shlex.split(command)
        except ValueError:
            return None
        flags = {"cat": r"-n", "head": r"-n|-\d+", "tail": r"-n|-\d+", "wc": r"-[lwc]+", "nl": r"-ba", "ls": r"-[1lhF]+", "grep": r"-[nicEFw]+", "rg": r"-[nilFwS]+|--files", "pwd": r"-P", "sed": r"-n"}
        if not words or words[0] not in flags:
            return None
        name, rest = words[0], words[1:]
        if name in ("head", "tail") and rest[:1] == ["-n"]:
            if not re.fullmatch(r"\d+", " ".join(rest[1:2])):
                return None
            rest = rest[2:]
        names = [w for w in rest if not re.fullmatch(flags[name], w)]
        if any(w.startswith("-") for w in names):              # an option that is not in the list: rg --pre=... starts a program
            return None
        if name == "sed" and not (rest[:1] == ["-n"] and names and re.fullmatch(r"\d+(,\d+)?p", names.pop(0))):
            return None
        if name in ("grep", "rg") and names and "--files" not in rest:
            names.pop(0)                                       # the text to look for
        found = [self.place(os.path.join(folder, w)) for w in names or ["."]]
        return [path for path, free in found if not free]

    async def codex(self, p, text):
        steps, turn = {}, {}
        inside = lambda path: os.path.relpath(path, self.d["folder"]) if path.startswith(self.d["folder"] + "/") else path

        def plain(command):
            try:
                words = shlex.split(command)
            except ValueError:
                return command
            return words[2] if len(words) == 3 and words[1] in ("-lc", "-c") else command

        def rows_of(changes):
            rows, paths = [], []
            for c in changes:
                paths.append(c["path"])
                kind, lines = c["kind"]["type"], c["diff"].splitlines()
                if c["kind"].get("move_path"):
                    paths.append(c["kind"]["move_path"])
                if len(changes) > 1 or kind == "delete" or len(paths) > 1:
                    rows.append("  " + " to ".join(paths[-2:] if c["kind"].get("move_path") else paths[-1:]) + {"add": "   new file", "delete": "   the file goes away"}.get(kind, ""))
                rows += [r if r[:1] in "+-" and r else " " + r[1:] for r in lines if not r.startswith(("@@", "\\"))] if kind == "update" else [("+" if kind == "add" else "-") + r for r in lines]
            return rows, paths, sum(r[0] == "+" for r in rows), sum(r[0] == "-" for r in rows)

        def begin(i):
            if i["type"] == "commandExecution":
                steps[i["id"]] = i, self.add("step", verb="RUN", what=seen(plain(i["command"])), right="runs")
            elif i["type"] == "fileChange":
                rows, paths, more, less = rows_of(i["changes"])
                steps[i["id"]] = i, self.add("step", verb="CHANGE", what=seen(", ".join(inside(x) for x in paths))[:300], right=f"+{more}  -{less}", rows=[seen(r) for r in rows[:14]], left=max(0, len(rows) - 14))
            elif i["type"] in ("mcpToolCall", "webSearch"):
                steps[i["id"]] = i, self.add("step", verb="WEB" if i["type"] == "webSearch" else "TOOL", what=seen(" ".join(str(i[k]) for k in ("server", "tool", "query") if i.get(k)))[:300], right="")

        def end(i):
            if i["type"] == "agentMessage":
                if i["text"] and turn.get("said") != i["id"]:
                    self.done()
                    self.grow(i["text"])
                self.done()
            elif i["id"] in steps:
                item, no, bad = steps[i["id"]][1], i.get("status") == "declined", i.get("status") in ("declined", "failed")
                if i["type"] == "commandExecution":
                    if not no:
                        self.d["facts"]["commands"] += item["verb"] == "RUN"
                    self.change(item, right="refused" if no else f"{(i.get('durationMs') or 0) / 1000:.0f} s" + (f"  error {i.get('exitCode')}" if bad else ""), bad=bad, out=[] if item["verb"] == "READ" else seen((i.get("aggregatedOutput") or "")[-4000:]).splitlines()[-6:])
                elif bad:
                    self.change(item, right="refused" if no else "failed", bad=True)
                elif i["type"] == "fileChange":
                    rows, paths, more, less = rows_of(i["changes"])
                    self.d["facts"]["more"] += more
                    self.d["facts"]["less"] += less
                    for x in paths:
                        self.touch(x, "changed")
                self.facts()

        async def may(m):
            """Every question of Codex. What this window does not know, it refuses."""
            a, item = m["params"], steps.get(m["params"].get("itemId"), (None, None))
            if m["method"] == "item/commandExecution/requestApproval":
                command = plain(a.get("command") or "")
                more = {k: a[k] for k in ("additionalPermissions", "networkApprovalContext") if a.get(k)}
                paths = None if more else self.reads(command, a.get("cwd") or self.d["folder"])
                if paths is not None and item[1]:
                    self.change(item[1], verb="READ")
                if paths == []:
                    return {"decision": "accept"}
                root = re.search(r"\b(pkexec|sudo|run0|doas)\b", command)
                note = (seen(str(a["reason"]))[:200].rstrip(". ") + ". " if a.get("reason") else "") + ("It needs administrator rights." if root else f"It runs as you, in {a.get('cwd') or self.d['folder']}.")
                ask = "run", "IT ASKS TO RUN THIS", command + (("\n" + json.dumps(more, indent=1)) if more else ""), note, None, "" if more else "run " + command
                if paths:
                    ask = "read", "IT ASKS TO READ THIS", "\n".join(paths), f"It is hidden or outside of the folder of this talk. What it reads goes to {self.d['partner']}. The command: {seen(command)[:200]}", None, "read " + "\n".join(paths)
            elif m["method"] == "item/fileChange/requestApproval" and item[0]:
                rows, paths, more, less = rows_of(item[0]["changes"])
                free = not a.get("grantRoot") and all(self.place(x)[1] for x in paths)
                ask = "change", "IT ASKS TO CHANGE THIS FILE" if len(paths) == 1 else f"IT ASKS TO CHANGE {len(paths)} FILES", "\n".join(paths), f"Lines: {more} new, {less} gone." + ("" if free else " It is hidden or outside of the folder of this talk."), rows, "change" if free else ""
            else:
                self.add("note", text=f"Codex asked for something that this window cannot show ({m['method']}). It got a No.")
                return None
            try:
                await self.allow(*ask)
            except Trouble as e:
                if "They say" in str(e) and turn.get("id"):      # a refusal has no field for the reason, so it follows as a message
                    turn["why"] = str(e)
                return {"decision": "decline"}
            return {"decision": "accept"}

        async def hear(m):
            method, a = m.get("method", ""), m.get("params") or {}
            if "id" in m and method:
                said = await may(m)
                c.send(id=m["id"], **({"result": said} if said else {"error": {"code": -32601, "message": "The user interface refused this."}}))
                if why := turn.pop("why", None):
                    c.n += 1
                    c.send(id=c.n, method="turn/steer", params={"threadId": self.d["session"], "expectedTurnId": turn["id"], "input": [{"type": "text", "text": why}]})
            elif a.get("threadId") not in (None, self.d.get("session")):
                pass                                             # a helper of Codex. Its questions still come here.
            elif method == "turn/started":
                turn["id"] = a["turn"]["id"]
            elif method == "item/agentMessage/delta":
                if turn.get("said") != a["itemId"]:
                    self.done()
                turn["said"] = a["itemId"]
                self.grow(a["delta"])
            elif method == "item/started":
                begin(a["item"])
            elif method == "item/completed":
                end(a["item"])
            elif method == "thread/tokenUsage/updated" and a.get("turnId") == turn.get("id"):
                u = a["tokenUsage"]
                self.d["facts"]["limit"] = u.get("modelContextWindow") or 0
                self.used(u["last"]["inputTokens"], u["last"]["outputTokens"], None)
            elif method == "turn/completed":
                turn["end"] = a["turn"]

        async with Codex(self.d["folder"]) as c:
            c.hear = hear
            # "untrusted" asks before each command, "read-only" before each change, and "user" sends the question to this window.
            # With "read-only", Codex also does not remember this folder as trusted, so settings that lie in it do not count.
            o = {"cwd": self.d["folder"], "approvalPolicy": "untrusted", "approvalsReviewer": "user", "sandbox": "read-only", "config": {"tools.view_image": False}, "developerInstructions": RULES.replace("{folder}", self.d["folder"]) + self.d.get("local", ""), **({} if self.d["model"] == "default" else {"model": self.d["model"]})}
            got = await c.ask("thread/resume", {"threadId": self.d["session"], "excludeTurns": True, **o}) if self.d.get("session") else await c.ask("thread/start", o)
            if got["approvalPolicy"] != "untrusted" or got["approvalsReviewer"] != "user":
                raise Trouble("Codex does not accept that this window is asked before each step. Nothing was started.")
            self.d["session"], self.d["facts"]["model"] = got["thread"]["id"], got["model"]
            self.facts()
            turn["id"] = (await c.ask("turn/start", {"threadId": self.d["session"], "input": [{"type": "text", "text": text}]}))["turn"]["id"]
            try:
                while "end" not in turn:
                    await hear(await c.read())
            except asyncio.CancelledError:
                c.send(method="turn/interrupt", id=0, params={"threadId": self.d["session"], "turnId": turn["id"]})
                try:
                    async with asyncio.timeout(4):
                        while (await c.read()).get("method") != "turn/completed":
                            pass
                except (asyncio.TimeoutError, Trouble):
                    pass
                for i, item in steps.values():
                    if item["right"] in ("", "runs"):
                        self.change(item, right="stopped", bad=True)
                raise
            if turn["end"]["status"] == "failed":
                self.add("error", text="Codex: " + str((turn["end"].get("error") or {}).get("message"))[:500])

    def edits(self, a, path):
        pairs = [(e.get("old_string", ""), e.get("new_string", "")) for e in a["edits"]] if isinstance(a.get("edits"), list) else [(a.get("old_string") or a.get("old_source") or "", a.get("new_string") or a.get("content") or a.get("new_source") or "")]
        if "content" in a:
            try:
                with open(path, encoding="utf-8") as f:
                    pairs = [(f.read(), a["content"])]
            except (OSError, UnicodeDecodeError):
                pass
        rows, more, less = [], 0, 0
        for old, new in pairs:
            r, x, y = difference(str(old), str(new))
            rows, more, less = rows + r, more + x, less + y
        return rows, more, less

    def step(self, name, a):
        path = str(a.get("file_path") or a.get("notebook_path") or a.get("path") or "")
        shown = os.path.relpath(path, self.d["folder"]) if path.startswith(self.d["folder"] + "/") else path
        if name in ("Edit", "Write", "MultiEdit", "NotebookEdit"):
            rows, more, less = self.edits(a, path)
            return self.add("step", verb="CHANGE", what=seen(shown), right=f"+{more}  -{less}", rows=[seen(r) for r in rows[:14]], left=max(0, len(rows) - 14), more=more, less=less)
        if name == "Bash":
            return self.add("step", verb="RUN", what=seen(str(a.get("command"))), right="")
        verb = {"Read": "READ", "Grep": "SEARCH", "Glob": "LIST", "WebFetch": "WEB", "WebSearch": "WEB", "Task": "HELPER", "Agent": "HELPER"}.get(name, name.upper()[:10])
        return self.add("step", verb=verb, what=seen(" ".join(str(x) for x in (a.get("pattern"), shown, a.get("url"), a.get("query"), a.get("description")) if x))[:300], right="")

    def result(self, item, name, a, begin, b):
        text = b.content if isinstance(b.content, str) else "\n".join(str(x.get("text", "")) for x in b.content or [] if isinstance(x, dict))
        bad, path = bool(b.is_error), str(a.get("file_path") or a.get("notebook_path") or "")
        if name == "Bash":
            if "user refused" not in text:
                self.d["facts"]["commands"] += 1
            self.change(item, right="refused" if "user refused" in text else f"{time.time() - begin:.0f} s" + ("  error" if bad else ""), bad=bad, out=[] if "user refused" in text else seen(text[-4000:]).splitlines()[-6:])
        elif bad:
            self.change(item, right="refused" if "user refused" in text else "failed", bad=True)
        elif item["verb"] == "CHANGE":
            self.d["facts"]["more"] += item["more"]
            self.d["facts"]["less"] += item["less"]
            self.touch(path, "changed")
        elif name == "Read":
            self.touch(path, "read")
            self.change(item, right=f"{len(text.splitlines())} lines")


def look(name, path, a):
    """(what the model gets, what you see)"""
    if name == "list_files":
        rows = sorted(os.scandir(path), key=lambda e: e.name)
        return "\n".join(e.name + ("/" if e.is_dir() else "") for e in rows[:2000]), f"{len(rows)} files"
    if name == "read_file":
        if not os.path.isfile(path):
            raise Trouble("This is not a file.")
        with open(path, encoding="utf-8", errors="replace") as f:
            rows = f.read(20_000_000).splitlines()
        start = max(1, a.get("start", 1))
        part = rows[start - 1:start + 1999]
        return cut("\n".join(f"{start + i}\t{r}" for i, r in enumerate(part)), 200_000) + (f"\n[{len(rows)} lines in total]" if len(part) < len(rows) else ""), f"{len(rows)} lines"
    r = subprocess.run(["rg", "-n", "--no-messages", "--max-columns", "300", "--max-count", "50", "--no-config", "-e", a["pattern"], "--", path], capture_output=True, text=True, errors="replace", timeout=60)
    if r.returncode == 2 and r.stderr:
        raise Trouble(r.stderr[:500])
    return cut(r.stdout), f"{len(r.stdout.splitlines())} found"


# ---------- the desk: all talks, and the window ----------
class Desk:
    def __init__(self):
        self.windows, self.talks, self.sizes = {}, {}, {}      # windows: is it on the screen now?
        self.now = ""
        for f in sorted(os.listdir(KEPT)) if os.path.isdir(KEPT) else []:
            d = load(f"{KEPT}/{f}", None) if f.endswith(".json") else None
            if isinstance(d, dict) and "items" in d and "history" in d:
                self.talks[d["id"]] = Talk(self, d)

    def tell(self, **k):
        raw = (json.dumps(k) + "\n").encode()
        for w in list(self.windows):
            w.write(raw)

    def rows(self):
        self.tell(t="talks", rows=[{"id": x.id, "title": x.d["title"] or "New talk", "state": x.state} for x in sorted(self.talks.values(), key=lambda x: x.id, reverse=True)[:40]])

    def call(self, talk, text):
        """A message on the desktop, if you do not see the window."""
        async def message():
            m = await asyncio.create_subprocess_exec("notify-send", "-a", "NERV", "-A", "open=Open", text, talk.d["title"] or "New talk", stdout=asyncio.subprocess.PIPE)
            if (await m.communicate())[0].strip() == b"open":
                self.now = talk.id
                await asyncio.create_subprocess_exec("nerv-menu", "ai", "open")
        if not any(self.windows.values()):
            t = asyncio.create_task(message())
            self.jobs.add(t)
            t.add_done_callback(self.jobs.discard)

    def book(self):
        return load(BOOK, {"partners": []})

    def partner(self, name):
        for r in self.book()["partners"]:
            if r["name"] == name:
                old = self.sizes.setdefault("row " + name, r)      # what we learned about the provider stays until the helper ends
                old.update(r)
                return Partner(old)
        raise Trouble(f"The provider {name} is gone. Choose another one with Ctrl+M." if name else "No provider yet. Run: nerv-ai add")

    def new(self, folder):
        b = self.book()
        last = b.get("last") or {}
        row = next((r for r in b["partners"] if r["name"] == last.get("partner")), b["partners"][0] if b["partners"] else {"name": "", "model": ""})
        d = {"id": f"{time.time():.3f}".replace(".", ""), "title": "", "folder": folder, "partner": row["name"], "model": last.get("model") if last.get("partner") == row["name"] else row.get("model", ""), "items": [], "history": [], "seconds": 0,
             "facts": {"memory": 0, "limit": 0, "sent": 0, "got": 0, "cost": None, "more": 0, "less": 0, "commands": 0, "files": {}, "model": ""}}
        self.talks[d["id"]] = Talk(self, d)
        self.place(self.talks[d["id"]], folder)
        return self.talks[d["id"]]

    def place(self, talk, folder):
        """The folder of a talk, and the rules that lie in it. Fixed after the first message."""
        folder = os.path.realpath(os.path.expanduser(folder.strip() or "~"))
        if not os.path.isdir(folder):
            raise Trouble(f"There is no folder {folder}")
        local = ""
        if not wide(folder):
            for n in ("AGENTS.md", "CLAUDE.md"):
                try:
                    with open(f"{folder}/{n}", encoding="utf-8") as f:
                        local = f"\n\nRules of this folder, from {n}:\n\n" + f.read(60_000)
                    break
                except (OSError, UnicodeDecodeError):
                    pass
        talk.d.update(folder=folder, rules=RULES.replace("{folder}", folder) + local, local=local)

    def show(self, talk):
        self.now = talk.id
        self.tell(t="talk", talk=talk.id, title=talk.d["title"], folder=talk.d["folder"].replace(HOME, "~", 1), partner=talk.d["partner"], model=talk.d["model"], items=talk.d["items"], ask=talk.ask, fresh=not talk.d["items"])
        talk.facts()
        if talk.d["partner"]:
            asyncio.create_task(self.size(talk))

    async def size(self, talk):
        """How large is the memory of this model? Only what the provider says, or what you wrote in ai.json."""
        name, model = talk.d["partner"], talk.d["model"]
        if (name, model) not in self.sizes:
            try:
                p = self.partner(name)
                if p.row.get("context"):
                    self.sizes[name, model] = p.row["context"]
                if p.kind not in PROGRAMS and not p.row.get("context"):
                    for m, s in await p.models():
                        self.sizes[name, m] = s
            except Exception:
                return
        if self.sizes.get((name, model)) and (talk.d["partner"], talk.d["model"]) == (name, model):
            talk.d["facts"]["limit"] = self.sizes[name, model]
            talk.facts()

    def move(self, talk, partner, model):
        """Another model in the same talk. Another kind of provider cannot read the history of the first one, so it gets the plain text."""
        p, old = self.partner(partner), None
        try:
            old = self.partner(talk.d["partner"])
        except Trouble:
            pass
        if talk.d["items"] and (old is None or old.name != p.name):
            plain = []
            for i in talk.d["items"]:
                who, text = ("user", i["text"]) if i["kind"] == "user" else ("assistant", i["text"]) if i["kind"] == "say" else ("assistant", f"[{i['verb']} {i['what']}: {i['right']}]") if i["kind"] == "step" else (None, "")
                if who and plain and plain[-1]["role"] == who:
                    plain[-1]["content"] += "\n\n" + text
                elif who:
                    plain.append({"role": who, "content": text})
            talk.d["history"] = plain
            talk.d["session"] = None
            talk.d["paid"] = talk.d["facts"]["cost"] or 0
            if p.kind in PROGRAMS and plain:
                talk.d["local"] += "\n\nThe talk until now:\n\n" + cut("\n\n".join(f"{m['role']}: {m['content']}" for m in plain), 60_000)
        talk.d.update(partner=partner, model=model)
        talk.d["facts"].update(limit=0, model="")
        b = self.book()
        b["last"] = {"partner": partner, "model": model}
        store(BOOK, b)

    async def order(self, d):
        do, talk = d.get("do"), self.talks.get(d.get("talk") or self.now)
        try:
            if do == "new" or not talk:
                folder = d.get("folder") or (talk.d["folder"] if talk else HOME)
                empty = next((x for x in self.talks.values() if not x.d["items"] and x.state == "idle"), None)
                if empty:
                    self.talks.pop(empty.id)
                talk = self.new(folder)
                self.rows()
                self.show(talk)
            if do == "show":
                self.show(talk)
            elif do == "say" and talk.state == "idle" and str(d.get("text", "")).strip():
                if not talk.d["partner"]:      # added while the window was open
                    b = self.new(talk.d["folder"])
                    self.talks.pop(b.id)
                    talk.d.update(partner=b.d["partner"], model=b.d["model"])
                talk.start(d["text"].strip())
            elif do == "answer" and talk.answer and not talk.answer.done():
                talk.answer.set_result((d.get("say"), str(d.get("why") or "")[:2000]))
            elif do == "stop" and talk.job and not talk.job.done():
                talk.job.cancel()
            elif do == "folder" and not talk.d["items"]:
                self.place(talk, d["folder"])
                self.show(talk)
            elif do == "book":      # nerv-ai add has just ended
                self.tell(t="hello", partners=[p["name"] for p in self.book()["partners"]])
                if not talk.d["items"]:
                    await self.order({"do": "new", "folder": talk.d["folder"]})
            elif do == "models":
                rows = self.book()["partners"]

                async def ask(r):
                    try:
                        self.tell(t="models", partner=r["name"], rows=[{"name": m, "size": s} for m, s in sorted(await Partner(dict(r)).models())])
                    except Exception as e:
                        self.tell(t="models", partner=r["name"], rows=[{"name": r["model"], "size": 0}] if r.get("model") else [], note=str(e)[:200])
                await asyncio.gather(*[ask(r) for r in rows])
            elif do == "model" and talk.state == "idle":
                self.move(talk, d["partner"], d["model"])
                self.show(talk)
        except Trouble as e:
            self.tell(t="note", text=str(e))

    async def window(self, r, w):
        self.windows[w] = True
        try:
            self.tell(t="hello", partners=[p["name"] for p in self.book()["partners"]])
            await self.order({"do": "show"})
            self.rows()
            while line := await r.readline():
                try:
                    d = json.loads(line)
                except ValueError:
                    continue
                if d.get("do") == "seen":
                    self.windows[w] = d.get("on") is True
                    continue
                t = asyncio.create_task(self.order(d))
                self.jobs.add(t)
                t.add_done_callback(self.jobs.discard)
        except (ConnectionError, ValueError):
            pass
        finally:
            self.windows.pop(w, None)
            w.close()

    jobs = set()

    async def serve(self):
        os.makedirs(DOOR, mode=0o700, exist_ok=True)
        path = DOOR + "/door"
        if os.path.exists(path):
            os.unlink(path)
        await asyncio.start_unix_server(self.window, path, limit=8_000_000)
        os.chmod(path, 0o600)
        quiet = 0
        while quiet < 30:      # no window and no work for 30 seconds: it ends
            await asyncio.sleep(1)
            quiet = 0 if self.windows or any(x.state != "idle" for x in self.talks.values()) else quiet + 1
        os.unlink(path)


async def link():
    """Joins the window to the helper, and starts it first if it does not run. The helper is a unit of its own: when the wall restarts, for example in an update that the helper runs, the work goes on."""
    for n in range(100):
        try:
            r, w = await asyncio.open_unix_connection(DOOR + "/door", limit=64_000_000)
            break
        except OSError:
            if n % 40 == 0:
                subprocess.run(["systemctl", "--user", "reset-failed", "nerv-ai"], capture_output=True)
                subprocess.run(["systemd-run", "--user", "--quiet", "--collect", "--unit=nerv-ai", "--property=KillMode=mixed", "nerv-ai", "serve"], capture_output=True)
            await asyncio.sleep(0.1)
    else:
        print(json.dumps({"t": "note", "text": "The helper does not start. See: journalctl --user -u nerv-ai"}), flush=True)
        return
    inp = asyncio.StreamReader(limit=8_000_000)
    await asyncio.get_running_loop().connect_read_pipe(lambda: asyncio.StreamReaderProtocol(inp), sys.stdin)

    async def there():
        while line := await inp.readline():
            w.write(line)
            await w.drain()

    async def back():
        while line := await r.readline():
            sys.stdout.buffer.write(line)
            sys.stdout.buffer.flush()
    await asyncio.wait({asyncio.create_task(there()), asyncio.create_task(back())}, return_when=asyncio.FIRST_COMPLETED)


# ---------- the terminal ----------
def add():
    print("Which provider? The text of your talks, and the files that it reads there, go to the one that you choose.\n")
    for i, (name, *_) in enumerate(KNOWN, 1):
        print(f"  {i:2}  {name}")
    n = input("\nNumber: ").strip()
    if not n.isdigit() or not 1 <= int(n) <= len(KNOWN):
        sys.exit("Nothing was added.")
    title, kind, base, more = KNOWN[int(n) - 1]
    base = re.sub(r"\{(.+?)\}", lambda m: input(m[1] + ": ").strip(), base)
    short = re.sub(r"[,(].*", "", title).strip() if "Another" not in title else ""
    name = input(f"A name for it{f' [{short}]' if short else ''}: ").strip() or short or "Own"
    row = {"name": name, "kind": kind, "base": base, **more}
    try:
        p = Partner(row)
    except Trouble as e:
        sys.exit(str(e))
    if kind in PROGRAMS:
        if not shutil.which(PROGRAMS[kind]):
            sys.exit(f"The program {PROGRAMS[kind]} is not on this computer. The README says how to add it.")
        print(f"It uses the sign-in of {PROGRAMS[kind]} itself. If you did not sign in yet, run this in a terminal once:  " + ("claude" if kind == "claude-code" else "codex login"))
    elif not more.get("free"):
        key = getpass.getpass("Key (you see nothing while you paste it)" + (", or Enter if you signed in with: ant auth login" if kind == "anthropic" else "") + ": ").strip()
        if key:
            subprocess.run(["secret-tool", "store", "--label", f"NERV: {name}", "service", "nerv-ai", "partner", name], input=key, text=True, check=True)
        elif kind != "anthropic":
            if near(base):
                row["free"] = True
            else:
                sys.exit("Without a key it does not work. Nothing was added.")
    try:
        models = sorted(m for m, _ in asyncio.run(p.models()))
    except Exception as e:
        print(f"\nIt gave no list of models: {str(e)[:300]}")
        models = []
    print("\nThe key works. " if models and not more.get("free") else "")
    while True:
        want = input(f"Model{f' (part of a name shows what fits, {len(models)} models)' if models else ' (the exact name)'}: ").strip()
        fits = [m for m in models if want.lower() in m.lower()]
        if want and (not models or want in models):
            break
        if len(fits) == 1:
            want = fits[0]
            break
        print("\n".join("  " + m for m in fits[:60]) or "  nothing fits")
    row["model"] = want
    b = load(BOOK, {"partners": []})
    b["partners"] = [r for r in b["partners"] if r["name"] != name] + [row]
    b["last"] = {"partner": name, "model": want}
    store(BOOK, b)
    try:
        import socket
        with socket.socket(socket.AF_UNIX) as d:
            d.connect(DOOR + "/door")
            d.sendall(b'{"do": "book"}\n')
    except OSError:      # the window is closed
        pass
    print(f"\nAdded: {name} with {want}. Open the window with Super+C.\nThe key is in the password store. Names and addresses are in {BOOK}")


def main():
    what, more = (sys.argv[1:] or [""])[0], sys.argv[2:]
    if what == "serve":
        asyncio.run(Desk().serve())
    elif what == "link":
        asyncio.run(link())
    elif what == "add":
        add()
    elif what == "list":
        b = load(BOOK, {"partners": []})
        for r in b["partners"]:
            print(f"{'*' if r['name'] == (b.get('last') or {}).get('partner') else ' '} {r['name']}   {r.get('model', '')}   {r.get('base') or r['kind']}")
        if not b["partners"]:
            print("No provider yet. Run: nerv-ai add")
    elif what == "remove" and len(more) == 1:
        b = load(BOOK, {"partners": []})
        if more[0] not in [r["name"] for r in b["partners"]]:
            sys.exit(f"There is no provider {more[0]}. See: nerv-ai list")
        b["partners"] = [r for r in b["partners"] if r["name"] != more[0]]
        store(BOOK, b)
        subprocess.run(["secret-tool", "clear", "service", "nerv-ai", "partner", more[0]])
        print("Deleted, also its key.")
    elif what == "here":
        subprocess.run(["quickshell", "ipc", "-p", "/etc/nerv/shell/wall.qml", "call", "ai", "here", os.getcwd()], check=True)
    elif what == "forget":
        subprocess.run(["systemctl", "--user", "stop", "nerv-ai"], capture_output=True)
        n = [f for f in os.listdir(KEPT)] if os.path.isdir(KEPT) else []
        for f in n:
            os.unlink(f"{KEPT}/{f}")
        print(f"Deleted: {len(n)} talks. What a provider keeps is not in your hands. Claude Code keeps its own talks in ~/.claude.")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        sys.exit("\nNothing was changed.")
    except subprocess.CalledProcessError as e:
        sys.exit(f"This did not work: {e.cmd[0]}. Is the password store open?")
