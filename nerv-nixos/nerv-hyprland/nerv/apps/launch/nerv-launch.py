"""Reads the files of Steam and starts a game through Steam. It never writes one of them.

nerv-launch list        the installed games, as JSON
nerv-launch run APPID   start this game; one line of JSON for each step, until its window is there
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
ROOTS = [f"{HOME}/.local/share/Steam", f"{HOME}/.steam/steam", f"{HOME}/.steam/root", f"{HOME}/.var/app/com.valvesoftware.Steam/.local/share/Steam"]
# Steam keeps its own tools among the games.
TOOLS = re.compile(r"^(Proton\b|Steam Linux Runtime|Steamworks Common|Steam Controller Configs)", re.I)


def read(path):
    """A file of Steam: "key" "value" and "key" { ... }. A damaged file gives what could be read."""
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            words = re.findall(r'"((?:[^"\\]|\\.)*)"|([{}])', f.read(4_000_000))
    except OSError:
        return {}
    top = {}
    stack, key = [top], None
    for text, brace in words:
        if brace == "{":
            new = {}
            if key is not None:
                stack[-1][key] = new
            stack.append(new)
            key = None
        elif brace == "}":
            if len(stack) > 1:
                stack.pop()
            key = None
        elif key is None:
            key = text.lower()
        else:
            stack[-1][key] = re.sub(r"\\(.)", r"\1", text)
            key = None
    return top


def number(v):
    return int(v) if isinstance(v, str) and v.isdigit() else 0


def folders():
    root = next((r for r in ROOTS if os.path.isdir(r + "/steamapps")), None)
    if not root:
        return None, []
    found = [root]
    for row in read(root + "/steamapps/libraryfolders.vdf").get("libraryfolders", {}).values():
        path = row.get("path") if isinstance(row, dict) else row
        if isinstance(path, str) and os.path.isdir(path + "/steamapps"):
            found.append(path)
    return root, list({os.path.realpath(p): p for p in found}.values())


def games():
    root, places = folders()
    out = {}
    for place in places:
        for path in glob.glob(glob.escape(place) + "/steamapps/appmanifest_*.acf"):
            d = read(path).get("appstate", {})
            if not isinstance(d, dict):
                d = {}
            app = d.get("appid", "")
            if not app.isdigit():
                app = re.sub(r"\D", "", os.path.basename(path))
                if not app:
                    continue
            name = d.get("name") if isinstance(d.get("name"), str) else ""
            if TOOLS.match(name) or app == "228980":
                continue
            flags, want, have = number(d.get("stateflags")), number(d.get("bytestodownload")), number(d.get("bytesdownloaded"))
            there = os.path.isdir(f"{place}/steamapps/common/{d.get('installdir') or '?'}")
            out[app] = {
                "id": app, "name": name or "NO NAME", "size": number(d.get("sizeondisk")), "last": number(d.get("lastplayed")),
                # Bit 4: complete. Bit 2: an update waits. A file that cannot be read gives 0.
                "ready": bool(flags & 4) and there, "update": max(0, want - have) if flags & 2 or want > have else 0, "waits": bool(flags & 2),
                "part": round(have / want, 3) if want and not flags & 4 else None, "damaged": not name or not flags,
                # Steam makes this folder when it first starts a Windows game.
                "proton": os.path.isdir(f"{place}/steamapps/compatdata/{app}"),
            }
    return {"root": root or "", "command": bool(starter(root)), "games": sorted(out.values(), key=lambda g: (-g["last"], g["name"].lower()))}


def starter(root):
    if root and "/com.valvesoftware.Steam/" in root and shutil.which("flatpak"):
        return ["flatpak", "run", "com.valvesoftware.Steam"]
    return ["steam"] if shutil.which("steam") else None


def running():
    for p in glob.glob("/proc/[0-9]*/comm"):
        try:
            with open(p) as f:
                if f.read().strip() == "steam":
                    return True
        except OSError:
            pass
    return False


def say(**k):
    print(json.dumps(k), flush=True)


def has_window(app):
    try:
        rows = json.loads(subprocess.run(["hyprctl", "-j", "clients"], capture_output=True, timeout=5).stdout)
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return False
    for w in rows:
        if w.get("class", "").lower() == f"steam_app_{app}":
            return True
        try:
            with open(f"/proc/{w['pid']}/environ", "rb") as f:
                if f"\0SteamAppId={app}\0".encode() in b"\0" + f.read() + b"\0" and w.get("class", "").lower() not in ("steam", "steamwebhelper"):
                    return True
        except (OSError, KeyError):
            pass
    return False


def run(app):
    data = games()
    game = next((g for g in data["games"] if g["id"] == app), None)
    if not game or not game["ready"]:
        return say(step="no", text="THIS GAME IS NOT COMPLETE")
    start = starter(data["root"])
    if not start:
        return say(step="no", text="THE COMMAND steam IS MISSING")
    alive = running()
    say(step="steam", text="RUNS" if alive else "STARTS NOW")
    if has_window(app):
        return say(step="window", text="IT RUNS ALREADY")
    # A group of its own. Otherwise a restart of the wall would end Steam and the game.
    own = ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice"] if shutil.which("systemd-run") else []
    try:
        subprocess.Popen(own + start + ([] if alive else ["-silent"]) + [f"steam://rungameid/{app}"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    except OSError as e:
        return say(step="no", text=str(e).upper())
    begin = time.time()
    while time.time() - begin < 900:
        time.sleep(0.7)
        if has_window(app):
            return say(step="window", text="")
        say(step="wait", text=int(time.time() - begin))
    say(step="no", text="NO WINDOW AFTER 15 MINUTES")


if __name__ == "__main__":
    if sys.argv[1:] == ["list"]:
        print(json.dumps(games()))
    elif len(sys.argv) == 3 and sys.argv[1] == "run" and sys.argv[2].isdigit():
        run(sys.argv[2])
    else:
        sys.exit(__doc__)
