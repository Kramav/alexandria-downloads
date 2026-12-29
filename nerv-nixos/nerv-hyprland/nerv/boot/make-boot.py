"""Draw the boot menu (GRUB) and start-up (Plymouth) pictures for one look.

make-boot.py theme.json out/ motion japanese|chinese logo.png screen|own      writes SVG files, theme.txt and nerv.script
Without the last two, no logo is drawn.
The build turns every SVG into a PNG.
"""
import base64
import json
import math
import pathlib
import sys

c = json.loads(pathlib.Path(sys.argv[1]).read_text())
out = pathlib.Path(sys.argv[2])
here = pathlib.Path(__file__).parent
CHINESE = sys.argv[4] == "chinese"
SERIF = f'font-family="Noto Serif CJK {"SC" if CHINESE else "JP"}" font-weight="900"'
WORDS = {"起動": "启动", "停止": "停止", "再起動": "重启", "封印": "封印", "待機": "待机"} if CHINESE else {}
NARROW = 'font-family="Barlow Condensed" font-weight="600"'


def save(name, w, h, body):
    p = out / name
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>', encoding="utf-8")


def hexa(x, y, r, style):
    pts = " ".join(f"{x + r * math.cos(math.pi / 3 * i + math.pi / 6):.1f},{y + r * math.sin(math.pi / 3 * i + math.pi / 6):.1f}" for i in range(6))
    return f'<polygon points="{pts}" {style}/>'


def stripes(w, h, color):
    return "".join(f'<polygon points="{x},{h} {x + h},0 {x + h + 30},0 {x + 30},{h}" fill="{color}"/>' for x in range(-h, w + 60, 60))


LOGO = len(sys.argv) > 6
if LOGO:
    data = base64.b64encode(pathlib.Path(sys.argv[5]).read_bytes()).decode()


def logo(x, y, size):
    """The logo, in the color of the lines or in its own colors."""
    if not LOGO:
        return ""
    tint = (f'<filter id="tint" color-interpolation-filters="sRGB"><feFlood flood-color="{c["line"]}"/>'
            '<feComposite in2="SourceAlpha" operator="in"/></filter>') if sys.argv[6] == "screen" else ""
    return (f'{tint}<image x="{x}" y="{y}" width="{size}" height="{size}" '
            f'{"filter='url(#tint)' " if tint else ""}href="data:image/png;base64,{data}"/>')


# --- Plymouth -------------------------------------------------------------
for name, style in {
    "cell-off": f'fill="none" stroke="{c["line"]}" stroke-opacity="0.35" stroke-width="3"',
    "cell-on": f'fill="{c["line"]}" stroke="{c["num"]}" stroke-width="3"',
    "cell-hot": f'fill="{c["num"]}" stroke="{c["ink"]}" stroke-width="3"',
}.items():
    save(f"plymouth/{name}.svg", 76, 86, hexa(38, 43, 38, style))
save("plymouth/stripe.svg", 2620, 28, stripes(2620, 28, c["line"]))


def title(name, big, small, color):
    size, base = (140, 459) if LOGO else (170, 170)
    save(f"plymouth/{name}.svg", 900, base + 130,
         logo(310, 9, 280)
         + f'<text x="450" y="{base}" text-anchor="middle" font-size="{size}" {SERIF} fill="{color}">{WORDS.get(big, big)}</text>'
         f'<text x="450" y="{base + size // 2 + 5}" text-anchor="middle" font-size="58" letter-spacing="10" {NARROW} fill="{c["ink"]}">{small}</text>')


for name, big, small in [("title", "起動", "MAGI SYSTEM START"), ("stop", "停止", "MAGI SYSTEM STOP"), ("again", "再起動", "MAGI SYSTEM RESTART")]:
    title(name, big, small, c["line"])
title("locked", "封印", "DISK PASSWORD", c["num"])
save("plymouth/box.svg", 760, 100,
     f'<polygon points="3,3 735,3 757,25 757,97 25,97 3,75" fill="{c["bg"]}" stroke="{c["line"]}" stroke-width="5"/>')
rgb = [str(round(int(c["bg"][i:i + 2], 16) / 255, 4)) for i in (1, 3, 5)]
script = (here / "nerv.script").read_text(encoding="utf-8")
script = script.replace("@BG@", ", ".join(rgb)).replace("@MOTION@", sys.argv[3])
script = script.replace("@TITLE@", "0.08" if LOGO else "0.2").replace("@CELLS@", "0.64" if LOGO else "0.58").replace("@BOX@", "0.66" if LOGO else "0.6")
ink = [str(round(int(c["ink"][i:i + 2], 16) / 255, 4)) for i in (1, 3, 5)]
(out / "plymouth/nerv.script").write_text(script.replace("@INK@", ", ".join(ink)), encoding="utf-8")

# --- GRUB -----------------------------------------------------------------
net = "".join(hexa(x * 104 + (y % 2) * 52, y * 90, 58, f'fill="none" stroke="{c["line"]}" stroke-opacity="0.1"') for y in range(13) for x in range(20))
magi = "".join(f'<polygon points="{p}" fill="{c["line"]}" fill-opacity="0.12" stroke="{c["line"]}" stroke-width="5"/>'
               f'<text x="{x}" y="{y}" text-anchor="middle" font-size="34" letter-spacing="2" {NARROW} fill="{c["line"]}">{n}</text>'
               f'<text x="{x}" y="{y + 70}" text-anchor="middle" font-size="60" {SERIF} fill="{c["line"]}">{WORDS.get("待機", "待機")}</text>'
               for p, x, y, n in [("245,2 625,2 625,182 545,262 325,262 245,182", 435, 90, "BALTHASAR · 2"),
                                  ("5,362 245,362 345,462 345,632 5,632", 172, 495, "CASPER · 3"),
                                  ("865,362 625,362 525,462 525,632 865,632", 698, 495, "MELCHIOR · 1")])
# Thin links that end on the block outlines, as in shell/kit/Magi.qml.
wires = f'<path d="M285 222L195 362M585 222L675 362M345 562H525" stroke="{c["line"]}" stroke-width="4"/>'
save("grub/background.svg", 1920, 1080,
     f'<rect width="1920" height="1080" fill="{c["bg"]}"/>{net}{stripes(1920, 26, c["line"])}'
     f'<g transform="translate(0 1054)">{stripes(1920, 26, c["line"])}</g>'
     f'{logo(116, 82, 200)}<text x="{345 if LOGO else 120}" y="190" font-size="110" {SERIF} fill="{c["line"]}">NERV</text>'
     f'<text x="{349 if LOGO else 124}" y="250" font-size="40" letter-spacing="4" {NARROW} fill="{c["ink"]}">CHOOSE A SYSTEM</text>'
     f'<g transform="translate(960 210)">{wires}{magi}</g>')
save("grub/select_c.svg", 8, 60, f'<rect width="8" height="60" fill="{c["line"]}"/>')
save("grub/select_w.svg", 12, 60, f'<rect width="12" height="60" fill="{c["line"]}"/>')
save("grub/select_e.svg", 24, 60, f'<polygon points="0,0 4,0 24,20 24,60 0,60" fill="{c["line"]}"/>')
(out / "grub/theme.txt").write_text(f'''title-text: ""
desktop-image: "background.png"
desktop-image-scale-method: "stretch"
desktop-color: "{c["bg"]}"
terminal-font: "Barlow Condensed SemiBold Regular 28"
terminal-box: "terminal_*.png"

+ boot_menu {{
  left = 6%  top = 30%  width = 42%  height = 52%
  item_font = "Barlow Condensed SemiBold Regular 28"
  item_color = "{c["ink"]}"
  selected_item_color = "{c["bg"]}"
  selected_item_pixmap_style = "select_*.png"
  item_height = 60  item_padding = 18  item_spacing = 10
  scrollbar = false
}}
+ progress_bar {{
  id = "__timeout__"
  left = 6%  top = 88%  width = 42%  height = 30
  fg_color = "{c["line"]}"  bg_color = "{c["bg"]}"  border_color = "{c["line"]}"
  text = "@TIMEOUT_NOTIFICATION_SHORT@"  text_color = "{c["ink"]}"
  font = "Barlow Condensed SemiBold Regular 28"
}}
''')
