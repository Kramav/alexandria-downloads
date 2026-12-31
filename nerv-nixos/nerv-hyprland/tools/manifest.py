"""Write nerv/files.sha256, the list that nerv-update uses to check a download and to find files changed by hand.

manifest.py            write the list
manifest.py --check    fail if the list is old
"""
import hashlib
import pathlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent / "nerv"
skip = {"files.sha256", "flake.lock"}       # nix may renew flake.lock by itself
lines = []
for p in sorted(root.rglob("*"), key=lambda p: p.relative_to(root).as_posix()):
    name = p.relative_to(root).as_posix()
    if p.is_file() and name not in skip and "__pycache__" not in name:
        data = p.read_bytes()
        if b"\0" not in data[:8000]:           # text, by the rule of Git: as Git and the download have it
            data = data.replace(b"\r\n", b"\n")
        lines.append(f"{hashlib.sha256(data).hexdigest()}  {name}\n")
text = "".join(lines)
target = root / "files.sha256"
if "--check" in sys.argv:
    sys.exit(0 if target.read_text() == text else "nerv/files.sha256 is old. Run: python tools/manifest.py")
target.write_text(text, newline="\n")
print(f"{len(lines)} files")
