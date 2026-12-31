"""Writes the 12 lessons of the window Listen as a guide: python tools/lessons.py  (--check: only says if the guide is old)."""
import json, os, re, sys

N = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
L = json.load(open(f"{N}/nerv/apps/listen/lessons.json", encoding="utf8"))
C = json.load(open(f"{N}/nerv/apps/listen/commands.json", encoding="utf8"))
OUT = f"{N}/wireshark-lessons.md"


def slug(t):
    return re.sub(r"[^\w\- ]", "", t.lower()).replace(" ", "-")


def table(head, rows):
    rows = [[str(c).replace("|", "\\|") for c in r] for r in [head, *rows]]
    w = [max(len(r[i]) for r in rows) for i in range(len(head))]
    line = lambda r: "| " + " | ".join(c.ljust(n) for c, n in zip(r, w)) + " |"
    return "\n".join([line(rows[0]), "|" + "|".join("-" * (n + 2) for n in w) + "|", *map(line, rows[1:])])


heads = [f"Lesson {i}: {l['title']}" for i, l in enumerate(L, 1)]
o = [f"""# Wireshark in {len(L)} short lessons

> **Takeaway:** you need no list of commands. Every filter is one sentence with three blocks: **what, is, value** (`ip.addr == 192.168.1.31`). Learn to say that sentence, and look up the first block when you need it.

> **Scope.** The written copy of the lessons in the window Listen of the NERV desktop ([README.md](README.md) §9.14). You can also do them in any Wireshark 4 on any system: open the practice record [practice.pcap](nerv/apps/listen/practice.pcap) with **File, Open**.

> **Sourcing note (2026-12-30).** Made by [tools/lessons.py](tools/lessons.py) from the file that the window uses. Each answer with a filter, and each command in the list at the end, was run with `tshark` 4.6 on the practice record. The record is made by [tools/practice.py](tools/practice.py): invented computers, no traffic of a real person.

> **Warning:** listen only in a network that is yours, or with permission in writing.

## Contents
"""]
o += [f"{i}. [{l['title']}](#{slug(h)})" for i, (l, h) in enumerate(zip(L, heads), 1)]
o += [f"{len(L) + 1}. [All {len(C)} commands, by what you want to know](#all-commands)", f"{len(L) + 2}. [Answers](#answers)"]
for h, l in zip(heads, L):
    o += [f"\n## {h}\n", f"**{l['say']}** {l['like']}\n"]
    if l.get("rows"):
        o += [table(["Who", "What it says", "In Wireshark"], [["you" if r[0] else "they", r[1], r[2]] for r in l["rows"]]) + "\n"]
    if l.get("blocks"):
        o += [table([f"`{b}`" for b in l["blocks"][0]], l["blocks"][1:]) + "\n"]
    if l.get("panes"):
        o += ["1. **The sieve** (top line): what you want to see. Green: understood. Red: a typing error.", "2. **The list:** one line for each packet: when, from, to, what kind.", "3. **The envelopes:** the packet that you clicked, from the outer envelope to the letter.", "4. **The raw bytes:** the same as numbers. You rarely need it.\n"]
    if l.get("points"):
        o += [f"- {p}" for p in l["points"]] + [""]
    t = l.get("task")
    if t:
        tip = t["tip"].replace("The number stands beside the line where you type. Write it down here.", "In Wireshark, the number stands at the bottom right.")
        tip = re.sub(r"Press Esc, then P: this opens the practice record\. |L brings you back here\.", "", tip).strip()
        tip = tip.replace("Find the talk with example.org and press F.", "Find the talk with example.org. Then: right click, Follow, TCP Stream.").replace("Write the name or the address.", "In Wireshark: Statistics, Conversations.")
        o += [f"**Your turn:** {t['ask']}\n", f"**Tip:** {tip}\n"]
o += [f"\n## All commands\n", f"The {len(C)} commands of the window, with plain names. Type one into the sieve.\n"]
o += [f"- **{c['name']}:** `{c['filter']}` {c['more']}" for c in C]
o += ["\n## Answers\n"]
for i, l in enumerate(L, 1):
    t = l.get("task")
    if t:
        o += [f"- **Lesson {i}:** " + (f"`{t['filter']}`" if "filter" in t else t["right"][0])]
text = "\n".join(o).replace("\n\n\n", "\n\n") + "\n"
if "--check" in sys.argv:
    sys.exit(0 if open(OUT, encoding="utf8").read() == text else "wireshark-lessons.md is old: python tools/lessons.py")
open(OUT, "w", encoding="utf8", newline="\n").write(text); print(OUT, text.count("\n"), "lines")
