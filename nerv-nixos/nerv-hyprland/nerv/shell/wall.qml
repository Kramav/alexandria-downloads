import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.kit

// The wall, the alarms and the key sheet. One program, started by nerv-shell.service.
ShellRoot {
    id: root
    property var alarm: null            // the one on screen now
    property var queue: []
    property var seen: []
    property bool keys: false
    property var binds: []

    function raise(a) { queue = queue.concat([a]); if (!alarm) next() }
    function next() {
        alarm = queue.length ? queue[0] : null;
        queue = queue.slice(1);
        if (!alarm) return;
        hide.restart();
        if (Look.sound) Quickshell.execDetached(["nerv-sound"]);
    }
    Connections {
        target: Sense
        function onSChanged() {
            const now = Sense.s.alarms;
            now.forEach(a => { if (root.seen.indexOf(a.id) < 0) root.raise(a) });
            root.seen = now.map(a => a.id);
        }
    }
    Timer {
        id: hide; interval: 7000
        onTriggered: { Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "NERV", root.alarm.text]); root.next() }
    }
    IpcHandler {
        target: "nerv"
        function keys(): void { list.running = true; root.keys = !root.keys }
        function alarm(text: string): void { root.raise({ id: "test", text: text }) }
        function state(): string { return JSON.stringify({ look: Look.look, clock: Look.clock, lines: Look.crt, motion: Look.motion, alarm: root.alarm ? root.alarm.text : "", keys: root.keys }) }
    }
    Process {
        id: list; command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { root.binds = JSON.parse(text).filter(b => b.description) } catch (e) {} } }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            readonly property var mon: Hyprland.monitorFor(modelData)
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "nerv-wall"
            color: Look.bg
            mask: Region {}
            Wall {
                anchors.fill: parent
                full: Quickshell.screens[0] === win.modelData
                covered: win.mon && win.mon.activeWorkspace ? win.mon.activeWorkspace.toplevels.values.length > 0 : false
            }
        }
    }
    Variants {
        model: root.alarm ? Quickshell.screens : []
        PanelWindow {
            id: aw
            required property var modelData
            screen: modelData
            anchors { left: true; right: true }
            implicitHeight: 420 * k
            readonly property real k: Math.min(modelData.width / 1920, modelData.height / 1080)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-alarm"
            color: Qt.alpha(Look.bg, 0.95)
            mask: Region {}                 // clicks go through to the window below
            Stripes { width: parent.width; height: 46 * aw.k; color: Look.bad }
            Stripes { width: parent.width; height: 46 * aw.k; color: Look.bad; anchors.bottom: parent.bottom }
            Column {
                anchors.centerIn: parent; scale: aw.k
                Word {
                    text: "非常事態"; size: 160; color: Look.bad; font.family: Look.serif; font.weight: Font.Black
                    height: 190; anchors.horizontalCenter: parent.horizontalCenter
                    SequentialAnimation on opacity {      // one slow pulse every two seconds, safe for people sensitive to flashes
                        running: Look.motion; loops: Animation.Infinite
                        NumberAnimation { to: 0.55; duration: 1000 }
                        NumberAnimation { to: 1; duration: 1000 }
                    }
                }
                Word { text: root.alarm ? root.alarm.text : ""; size: 66; color: Look.ink; font.letterSpacing: 4; anchors.horizontalCenter: parent.horizontalCenter }
            }
        }
    }
    LazyLoader {
        active: root.keys
        PanelWindow {
            id: kw
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-keys"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: Qt.alpha(Look.bg, 0.94)
            function combo(b) {
                const m = []; if (b.modmask & 64) m.push("Super"); if (b.modmask & 4) m.push("Ctrl"); if (b.modmask & 8) m.push("Alt"); if (b.modmask & 1) m.push("Shift");
                return m.concat([b.key]).join(" + ")
            }
            Item {
                anchors.fill: parent; focus: true
                Keys.onPressed: root.keys = false
                MouseArea { anchors.fill: parent; onClicked: root.keys = false }
                Column {
                    anchors.centerIn: parent; spacing: 30
                    scale: Math.min(1, kw.width / 1920, kw.height / 1080)
                    Word { text: "SHORTCUTS"; size: 56; font.family: Look.serif; font.weight: Font.Black; color: Look.line }
                    Grid {
                        flow: Grid.TopToBottom; rows: Math.ceil(root.binds.length / 2); columnSpacing: 90; rowSpacing: 8
                        Repeater {
                            model: root.binds
                            Row {
                                required property var modelData
                                Word { width: 330; text: kw.combo(modelData); size: 30; color: Look.num }
                                Word { width: 400; text: modelData.description; size: 30; color: Look.ink }
                            }
                        }
                    }
                    Word { text: "Press any key to close"; size: 24; opacity: 0.7 }
                }
            }
        }
    }
}
