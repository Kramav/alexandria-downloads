"""Build one look: fill the templates with the colors of one JSON file.

make-look.py orange.json templates/ out/
In a template, @line@ becomes #ff7a00, @line:hex@ becomes ff7a00 and @line:rgb@ becomes 255, 122, 0.
@line:wide@ becomes 65535,31354,0, the same with 16 bits for each part.
@@ becomes @, for a file that uses this sign itself.
"""
import json
import pathlib
import re
import sys

look = json.loads(pathlib.Path(sys.argv[1]).read_text())
colors = {k: v for k, v in look.items() if isinstance(v, str)}
colors |= {f"t{i}": c for i, c in enumerate(look["term"])}
out = pathlib.Path(sys.argv[3])


def fill(m):
    if m[0] == "@@":
        return "@"
    c = colors[m[1]]                  # an unknown name stops the build
    if m[2] == ":hex":
        return c[1:]
    if m[2] == ":rgb":
        return ", ".join(str(int(c[i:i + 2], 16)) for i in (1, 3, 5))
    if m[2] == ":wide":
        return ",".join(str(int(c[i:i + 2], 16) * 257) for i in (1, 3, 5))
    return c


for src in sorted(pathlib.Path(sys.argv[2]).rglob("*.in")):
    dst = out / src.relative_to(sys.argv[2]).with_suffix("")
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_text(re.sub(r"@@|@(\w+)(:hex|:rgb|:wide)?@", fill, src.read_text(encoding="utf-8")), encoding="utf-8")
