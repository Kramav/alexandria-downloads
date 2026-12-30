# The palette "nerv" for mitmproxy. The names mean the colors of the terminal, so they follow the look:
# dark blue = the orange of the frames, brown = yellow, light gray = the text.
from mitmproxy.tools.console import palettes as _p


class _Nerv(_p.LowDark):
    high = None
    low = {
        **_p.LowDark.low,
        "background": ("light gray", "default"), "title": ("yellow,bold", "default"),
        "heading": ("black,bold", "dark blue"), "heading_key": ("white,bold", "dark blue"), "heading_inactive": ("dark blue", "black"),
        "key": ("yellow", "default"), "head": ("dark blue,bold", "default"), "text": ("light gray", "default"),
        "option_selected": ("black", "dark blue"), "option_selected_key": ("black,bold", "dark blue"), "option_active": ("yellow", "default"), "option_active_selected": ("white,bold", "dark blue"),
        "method_get": ("light green", "default"), "method_post": ("yellow", "default"), "method_put": ("light blue", "default"), "method_delete": ("light red", "default"), "method_head": ("dark cyan", "default"),
        "scheme_http": ("light red", "default"), "scheme_https": ("dark gray", "default"),      # without encryption: red
        "url_punctuation": ("dark gray", "default"), "url_domain": ("white", "default"), "url_filename": ("light blue", "default"), "url_extension": ("dark gray", "default"), "url_query_key": ("yellow", "default"), "url_query_value": ("dark cyan", "default"),
        "focus": ("yellow,bold", "default"), "code_200": ("light green", "default"), "code_300": ("dark cyan", "default"), "code_400": ("yellow", "default"), "code_500": ("light red,bold", "default"),
        "header": ("dark blue", "default"), "highlight": ("white,bold", "default"), "intercept": ("yellow", "default"), "error": ("light red", "default"), "warn": ("yellow", "default"), "alert": ("light red,bold", "default"),
        "name": ("dark blue", "default"), "string": ("light green", "default"), "number": ("dark cyan", "default"), "boolean": ("dark cyan", "default"), "comment": ("dark gray", "default"),
        "from_client": ("yellow", "default"), "to_client": ("light green", "default"),
        "focusfield": ("black", "dark blue"), "commander_command": ("yellow,bold", "default"), "commander_hint": ("dark gray", "default"),
    }


_p.palettes["nerv"] = _Nerv()
from mitmproxy.tools.console import consoleaddons as _c
_c.console_palettes.append("nerv")
_load = _c.ConsoleAddon.load


def _with_nerv(self, loader):
    """The same options, but the palette starts as nerv. A palette in ~/.mitmproxy/config.yaml wins."""
    add = loader.add_option
    loader.add_option = lambda name, kind, default, *a, **k: add(name, kind, "nerv" if name == "console_palette" else default, *a, **k)
    try:
        _load(self, loader)
    finally:
        del loader.add_option


_c.ConsoleAddon.load = _with_nerv
