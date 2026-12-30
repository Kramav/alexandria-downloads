"""Draw the boot menu (GRUB) and start-up (Plymouth) pictures for one look.

make-boot.py theme.json out/ motion japanese|chinese logo.png screen|own      writes SVG files, theme.txt and nerv.script
Without the last two, no logo is drawn. The build turns every SVG into a PNG.
All places are the same as in shell/kit/Page.qml, so nothing jumps from the boot menu to the desktop.
"""
import base64
import json
import math
import pathlib
import re
import sys

c = json.loads(pathlib.Path(sys.argv[1]).read_text())
out = pathlib.Path(sys.argv[2])
here = pathlib.Path(__file__).parent
CHINESE = sys.argv[4] == "chinese"
SERIF = f'font-family="Noto Serif CJK {"SC" if CHINESE else "JP"}" font-weight="900"'
WORDS = {"起動": "启动", "停止": "停止", "再起動": "重启", "封印": "封印", "待機": "待机"} if CHINESE else {}
NARROW, MONO = 'font-family="Barlow Condensed" font-weight="500"', 'font-family="IBM Plex Mono" font-weight="400"'
LOGO = len(sys.argv) > 6
picture = base64.b64encode(pathlib.Path(sys.argv[5]).read_bytes()).decode() if LOGO else ""


def save(name, w, h, body):
    p = out / name
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>', encoding="utf-8")


def text(x, y, size, what, color, font=MONO, more=""):
    return f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" {font} fill="{color}" {more}>{what}</text>'


def logo(x, y, size):
    """The logo, in the color of the lines or in its own colors."""
    if not LOGO:
        return ""
    tint = (f'<filter id="tint" color-interpolation-filters="sRGB"><feFlood flood-color="{c["line"]}"/>'
            '<feComposite in2="SourceAlpha" operator="in"/></filter>') if sys.argv[6] == "screen" else ""
    return (f'{tint}<image x="{x}" y="{y}" width="{size}" height="{size}" '
            f'{"filter='url(#tint)' " if tint else ""}href="data:image/png;base64,{picture}"/>')


# --- The three MAGI, as in shell/kit/Cells.js -------------------------------
R, MIDDLE = 15.5, 'text-anchor="middle"'
SHAPES = [("BALTHASAR · 2", [(-190, -330), (190, -330), (190, -150), (110, -70), (-110, -70), (-190, -150)], 0, -215, 0),
          ("CASPER · 3", [(-430, 30), (-190, 30), (-90, 130), (-90, 300), (-430, 300)], -275, 180, -6),
          ("MELCHIOR · 1", [(430, 30), (190, 30), (90, 130), (90, 300), (430, 300)], 275, 180, 6)]
LINKS = [(-150, -110, -240, 30), (150, -110, 240, 30), (-90, 230, 90, 230)]


def hexa(x, y, r, style):
    return f'<polygon points="{" ".join(f"{x + r * math.cos(math.pi / 3 * i + math.pi / 6):.1f},{y + r * math.sin(math.pi / 3 * i + math.pi / 6):.1f}" for i in range(6))}" {style}/>'


def chance(n):
    x = math.sin(n * 127.1) * 43758.5
    return x - math.floor(x)


def inside(p, x, y):
    hit = False
    for (ax, ay), (bx, by) in zip(p, p[-1:] + p[:-1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            hit = not hit
    return hit


def cells(n, k):
    """The middle of each hexagon of one block, and its fixed chance."""
    _, p, mx, my, side = SHAPES[n]
    p = [(x * k, y * k) for x, y in p]
    x0, x1, y0, y1 = min(x for x, _ in p), max(x for x, _ in p), min(y for _, y in p), max(y for _, y in p)
    w, count, found = R * math.sqrt(3), 0, []
    for j in range(math.ceil((y1 - y0 + R) / (R * 1.5))):
        for i in range(math.ceil((x1 - x0 + w) / w)):
            x, y = x0 + i * w + (j % 2) * w / 2, y0 + j * R * 1.5
            corners = [(x + 13.4 * math.cos(math.pi / 3 * a + math.pi / 6), y + 13.4 * math.sin(math.pi / 3 * a + math.pi / 6)) for a in range(6)]
            if all(inside(p, *q) for q in corners) and not (abs(x - mx * k - side) < 80 and -46 < y - my * k < 54):
                found.append((x, y, chance(count + n * 99)))
            count += 1
    return found


def magi(k, words):
    """Empty blocks around (0, 0)."""
    o = "".join(f'<path d="M{a * k:.1f} {b * k:.1f}L{x * k:.1f} {y * k:.1f}" stroke="{c["line"]}" stroke-opacity="0.55" stroke-width="1.2"/>' for a, b, x, y in LINKS)
    for n, (name, _, x, y, side) in enumerate(SHAPES):
        o += "".join(hexa(cx, cy, 13, f'fill="none" stroke="{c["line"]}" stroke-opacity="{0.16 + 0.07 * z:.2f}"') for cx, cy, z in cells(n, k))
        o += text(x * k + side, y * k - 16, 24, name, c["name"], NARROW, MIDDLE + ' letter-spacing="2"')
        if words:
            o += text(x * k + side, y * k + 36, 44, WORDS.get("待機", "待機"), c["line"], SERIF, MIDDLE)
    return o + text(0, 30 * k, round(38 * k + 2), "MAGI", c["line"], SERIF, MIDDLE)


# --- Plymouth: parts that nerv.script puts in place, because it knows the size of the screen ---
K = 0.98
for name, words in ("magi", False), ("wait", True):
    save(f"plymouth/{name}.svg", 880, 680, f'<g transform="translate(440 340)">{magi(K, words)}</g>')
for n in range(3):      # the filled cells of each block, in the same frame
    save(f"plymouth/fill{n}.svg", 880, 680, '<g transform="translate(440 340)">' + "".join(hexa(x, y, 13.3, f'fill="{c["line"]}" fill-opacity="{0.6 + 0.25 * z:.2f}"') for x, y, z in cells(n, K)) + "</g>")
for name, big, small, color in [("title", "起動", "MAGI SYSTEM START", c["line"]), ("stop", "停止", "MAGI SYSTEM STOP", c["line"]), ("again", "再起動", "MAGI SYSTEM RESTART", c["line"]), ("locked", "封印", "DISK PASSWORD", c["num"])]:
    save(f"plymouth/{name}.svg", 1100, 120, text(20, 104, 80 if len(big) > 2 else 104, WORDS.get(big, big), color, SERIF) + text(300, 100, 60, small, color, SERIF))
save("plymouth/line.svg", 8, 8, f'<rect width="8" height="8" fill="{c["line"]}"/>')
save("plymouth/dot.svg", 40, 40, hexa(20, 20, 17, f'fill="{c["line"]}"'))
part = lambda name: ", ".join(str(round(int(c[name][i:i + 2], 16) / 255, 4)) for i in (1, 3, 5))
script = (here / "nerv.script").read_text(encoding="utf-8")
rows = {"@TOP%d@" % n: str(round(min(y for _, y, _ in cells(n, K)) + 340 - 14)) for n in range(3)} | {"@END%d@" % n: str(round(max(y for _, y, _ in cells(n, K)) + 340 + 14)) for n in range(3)}
for key, value in ({"@BG@": part("bg"), "@INK@": part("ink"), "@MOTION@": sys.argv[3]} | rows).items():
    script = script.replace(key, value)
assert not re.search(r"@\w+@", script)
(out / "plymouth/nerv.script").write_text(script, encoding="utf-8")

# --- GRUB: one picture for the whole screen, stretched to its size ---
K = 0.878
save("grub/background.svg", 1920, 1080,
     f'<rect width="1920" height="1080" fill="{c["bg"]}"/>{logo(58, 66, 124)}{text(300, 150, 60, "NERV", c["line"], SERIF)}{text(300, 192, 24, "CHOOSE A SYSTEM", c["ink"])}'
     f'<rect y="1028" width="790" height="1.2" fill="{c["line"]}" fill-opacity="0.6"/><g transform="translate(1340 563)">{magi(K, True)}</g>')
save("grub/select_c.svg", 8, 42, f'<rect width="8" height="42" fill="{c["line"]}"/>')
save("grub/select_w.svg", 300, 42, f'<rect width="300" height="42" fill="{c["line"]}"/>')      # the bar grows out of the left edge
save("grub/select_e.svg", 8, 42, f'<rect width="8" height="42" fill="{c["line"]}"/>')
# The letters have one size on every screen. So the list gets relatively wider on a small one, and the name of an older system stays whole.
(out / "grub/theme.txt").write_text(f'''title-text: ""
desktop-image: "background.png"
desktop-image-scale-method: "stretch"
desktop-color: "{c["bg"]}"
terminal-font: "IBM Plex Mono Regular 24"
terminal-box: "terminal_*.png"

+ boot_menu {{
  left = 0  top = 21%  width = 8%+700  height = 60%
  item_font = "IBM Plex Mono Regular 24"
  item_color = "{c["ink"]}"
  selected_item_color = "{c["bg"]}"
  selected_item_pixmap_style = "select_*.png"
  icon_width = 0  icon_height = 0  item_icon_space = 0
  item_height = 42  item_padding = 0  item_spacing = 6
  scrollbar = false
}}
+ label {{
  id = "__timeout__"
  left = 300  top = 94%-36  width = 490
  text = "STARTS IN %d S"
  font = "IBM Plex Mono Regular 24"
  color = "{c["num"]}"
}}
+ progress_bar {{
  id = "__timeout__"
  left = 0  top = 94%  width = 41%  height = 10
  fg_color = "{c["line"]}"  bg_color = "{c["bg"]}"  border_color = "{c["bg"]}"
  text = ""
}}
''')
