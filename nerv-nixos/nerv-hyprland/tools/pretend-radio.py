"""A pretend music player for the test "tape": a radio. No length, no next song, and a title that tries to load a picture."""
import sys

import gi
from gi.repository import Gio, GLib

XML = """<node><interface name="org.mpris.MediaPlayer2"><method name="Raise"/><method name="Quit"/>
<property name="Identity" type="s" access="read"/><property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
<property name="HasTrackList" type="b" access="read"/><property name="SupportedUriSchemes" type="as" access="read"/><property name="SupportedMimeTypes" type="as" access="read"/></interface>
<interface name="org.mpris.MediaPlayer2.Player"><method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/><method name="Play"/>
<property name="PlaybackStatus" type="s" access="read"/><property name="Metadata" type="a{sv}" access="read"/><property name="Position" type="x" access="read"/>
<property name="Rate" type="d" access="read"/><property name="MinimumRate" type="d" access="read"/><property name="MaximumRate" type="d" access="read"/><property name="Volume" type="d" access="read"/>
<property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/><property name="CanPlay" type="b" access="read"/>
<property name="CanPause" type="b" access="read"/><property name="CanSeek" type="b" access="read"/><property name="CanControl" type="b" access="read"/></interface></node>"""
V = GLib.Variant
now = {"Identity": V("s", "Radio"), "CanQuit": V("b", False), "CanRaise": V("b", False), "HasTrackList": V("b", False), "SupportedUriSchemes": V("as", []), "SupportedMimeTypes": V("as", []),
       "PlaybackStatus": V("s", "Playing"), "Position": V("x", 4000000), "Rate": V("d", 1), "MinimumRate": V("d", 1), "MaximumRate": V("d", 1), "Volume": V("d", 1),
       "Metadata": V("a{sv}", {"mpris:trackid": V("o", "/radio"), "xesam:title": V("s", sys.argv[1]), "mpris:artUrl": V("s", "http://127.0.0.1:8099/cover.png")}),
       **{k: V("b", k in ("CanPlay", "CanPause", "CanControl")) for k in ("CanGoNext", "CanGoPrevious", "CanPlay", "CanPause", "CanSeek", "CanControl")}}
PATH, PLAYER = "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player"


def call(bus, sender, path, interface, method, args, answer):
    print(method, flush=True)
    if method in ("Pause", "PlayPause", "Play", "Stop"):
        on = method == "Play" or method == "PlayPause" and now["PlaybackStatus"].unpack() != "Playing"
        now["PlaybackStatus"] = V("s", "Playing" if on else "Paused")
        bus.emit_signal(None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged", V("(sa{sv}as)", (PLAYER, {"PlaybackStatus": now["PlaybackStatus"]}, [])))
    answer.return_value(None)


def ready(bus, name):
    for i in Gio.DBusNodeInfo.new_for_xml(XML).interfaces:
        bus.register_object(PATH, i, call, lambda b, s, p, i, name: now[name], None)


Gio.bus_own_name(Gio.BusType.SESSION, "org.mpris.MediaPlayer2.radio", Gio.BusNameOwnerFlags.NONE, ready, None, None)
GLib.MainLoop().run()
