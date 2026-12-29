import QtQuick
import Quickshell
import Quickshell.Io
// Caps Lock and the language of the keyboard, for the password screens. Hyprland knows both.
// The login runs without Hyprland: there the lamp on the keyboard and the settings of nerv.nix answer.
Scope {
    id: k
    property bool caps: false
    property string layout: (Quickshell.env("XKB_DEFAULT_LAYOUT") || "").split(",")[0]
    function ask() { soon.restart() }     // a short time after the last key, so that fast typing asks only once
    Component.onCompleted: ask()
    Timer { id: soon; interval: 120; onTriggered: if (p.running) restart(); else p.running = true }
    Process {
        id: p
        command: ["sh", "-c", "hyprctl devices -j 2>/dev/null || cat /sys/class/leds/*capslock/brightness"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const all = JSON.parse(text).keyboards, main = all.find(b => b.main) || all[0];
                    k.caps = all.some(b => b.capsLock); k.layout = main.active_keymap;
                } catch (e) { k.caps = /[1-9]/.test(text) }
            }
        }
    }
}
