"""Count how much of Kali's default tool list config/kali.nix covers.

Run from anywhere:  python tools/coverage.py
Fails (exit 1) if kali-default.tsv says a tool is included but kali.nix lacks it.
"""
import collections
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent
nix = (root / "config" / "kali.nix").read_text(encoding="utf-8")
nix = re.sub(r"#.*", "", nix)
body = nix[nix.index("toolsets = with pkgs;"):nix.index("unfreeTools =")]
groups = {g: t.split() for g, t in re.findall(r"(\w+) = \[(.*?)\]", body, re.S)}
listed = {name for tools in groups.values() for name in tools}

rows = [
    line.split("\t")
    for line in (root / "tools" / "kali-default.tsv").read_text(encoding="utf-8").splitlines()
    if line and not line.startswith("#")
]
wrong = [r[0] for r in rows if r[1] == "included" and r[2] not in listed]
count = collections.Counter(r[1] for r in rows)
covered = count["included"] + count["module"]

print(f"kali.nix: {len(listed)} packages in {len(groups)} groups")
print(f"Kali default list: {len(rows)} tools")
print(f"  covered by kali.nix:            {covered} ({100 * covered / len(rows):.0f}%)")
print(f"  in nixpkgs, not in kali.nix:    {count['available']}")
print(f"  not in nixpkgs, use distrobox:  {count['missing']}")
print("  missing:", ", ".join(r[0] for r in rows if r[1] == "missing"))
if wrong:
    print("FAIL: marked included but not in kali.nix:", ", ".join(wrong))
    sys.exit(1)
