import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.kit
import "kit/Geo.js" as Geo

// The wall, the alerts, the power vote and the key sheet. One program, started by nerv-shell.service.
ShellRoot {
    id: root
    property var alarm: null            // the one on screen now
    property var queue: []
    property var seen: []
    property var last: null             // the last alert with an advised action, and when it left the screen
    property double lastUntil: 0
    property bool keys: false
    property var binds: []
    property string power: ""           // the running power vote
    property var vote: null
    readonly property real barHeight: 44

    // Messages wait while the vote is on screen.
    function quiet(on) { Quickshell.execDetached(["swaync-client", on ? "--inhibitor-add" : "--inhibitor-remove", "nerv-vote"]) }
    onPowerChanged: quiet(power !== "")
    Component.onCompleted: quiet(false)

    // A band is urgent: it goes in front of the strips that wait.
    function raise(a) {
        const old = queue.filter(q => q.id !== a.id);
        queue = a.kind === "band" ? old.filter(q => q.kind === "band").concat([a], old.filter(q => q.kind !== "band")) : old.concat([a]);
        if (!alarm || a.kind === "band" && alarm.kind !== "band") next();
    }
    function next() {
        if (alarm) Quickshell.execDetached(["notify-send", "-u", alarm.kind === "band" ? "critical" : "low", "-a", "NERV", alarm.text]);
        alarm = queue.length ? queue[0] : null;
        queue = queue.slice(1);
        if (!alarm) return;
        if (alarm.act) { last = alarm; lastUntil = Date.now() + 70000 }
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
    Timer { id: hide; interval: root.alarm && root.alarm.kind === "band" ? 8000 : 6000; onTriggered: root.next() }
    IpcHandler {
        target: "nerv"
        function keys(): void { list.running = true; root.keys = !root.keys }
        function event(json: string): void { try { const a = JSON.parse(json); if (a.id && a.text) root.raise(a) } catch (e) {} }
        // The advised action. It works while the alert shows, and one minute longer.
        function act(): void {
            if (!root.last || Date.now() > root.lastUntil) { Quickshell.execDetached(["notify-send", "-u", "low", "-a", "NERV", "No action is waiting"]); return }
            const a = root.last.act; root.last = null;
            Quickshell.execDetached(["nerv-act"].concat(a));
            if (root.alarm) { hide.stop(); root.next() }
        }
        function power(kind: string): string {
            if (["off", "restart", "sleep"].indexOf(kind) < 0) return "unknown";
            root.keys = false; if (!root.power) root.power = kind;
            return "voting";
        }
        function state(): string {
            return JSON.stringify({ look: Look.look, clock: Look.clock, lines: Look.crt, motion: Look.motion, glass: Look.glass, behind: Look.behind, alarm: root.alarm ? root.alarm.text : "", kind: root.alarm ? root.alarm.kind : "", keys: root.keys,
                task: Sense.task, magi: Sense.s.magi, sync: Sense.s.sync, pilot: Math.max(...Sense.pilot) * 10, vote: root.vote ? root.vote.state() : null })
        }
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
            readonly property var space: mon ? mon.activeWorkspace : null
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "nerv-wall"
            color: Look.bg
            mask: Region {}
            Wall {
                anchors.fill: parent
                full: Quickshell.screens[0] === win.modelData && root.power === ""      // never two MAGI at once
                covered: win.space ? win.space.toplevels.values.length > 0 : false
                hidden: covered && (!Look.glass || win.space.hasFullscreen) || root.power !== ""
            }
        }
    }

    component Pressed: Hint { keys: root.alarm && root.alarm.advice ? [[root.alarm.act ? "SUPER+A" : "", root.alarm.advice]] : [] }
    // Alerts that can wait: a slim strip below the bar. Clicks go through it.
    Variants {
        model: root.alarm && root.alarm.kind !== "band" ? Quickshell.screens : []
        PanelWindow {
            id: sw
            required property var modelData
            readonly property real k: Math.min(modelData.width / 1920, 1)
            readonly property var a: root.alarm || ({})
            screen: modelData
            anchors { top: true; left: true; right: true }
            margins.top: root.barHeight
            implicitHeight: 68 * k
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-strip"
            color: "transparent"
            mask: Region {}
            Item {
                width: 1920; height: 68; scale: sw.k; transformOrigin: Item.TopLeft
                NumberAnimation on y { from: Look.motion ? -68 : 0; to: 0; duration: 240; easing.type: Easing.OutCubic }
                Rectangle { width: sw.width / sw.k; height: 58; color: Look.soft }
                Stripes { y: 58; width: sw.width / sw.k; height: 10; color: Look.soft }
                Row {
                    x: 34; spacing: 36; height: 58
                    Title { text: "注意"; size: 42; color: Look.bg; anchors.verticalCenter: parent.verticalCenter }
                    Word { visible: !!sw.a.code; text: "CODE: " + (sw.a.code || ""); size: 42; font.weight: Font.Bold; font.letterSpacing: 2; color: Look.bg; anchors.verticalCenter: parent.verticalCenter }
                    Word { text: sw.a.title || sw.a.text || ""; size: 36; font.weight: Font.Bold; font.letterSpacing: 2; color: Look.bg; anchors.verticalCenter: parent.verticalCenter }
                    Word { visible: !!sw.a.file; text: (sw.a.file || "").toUpperCase(); size: 30; font.letterSpacing: 2; color: Look.bg; width: Math.min(implicitWidth, 420); elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter }
                }
                Pressed { visible: keys.length > 0; x: sw.width / sw.k - 34 - width; y: 7 }
            }
        }
    }
    // Alerts for now: the full band.
    Variants {
        model: root.alarm && root.alarm.kind === "band" ? Quickshell.screens : []
        PanelWindow {
            id: aw
            required property var modelData
            readonly property real k: Math.min(modelData.width / 1920, modelData.height / 1080)
            readonly property var a: root.alarm || ({})
            screen: modelData
            anchors { left: true; right: true }
            implicitHeight: 460 * k
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-alarm"
            color: Qt.alpha(Look.bg, 0.96)
            mask: Region {}
            Stripes { width: parent.width; height: 44 * aw.k; color: Look.alert }
            Stripes { width: parent.width; height: 44 * aw.k; color: Look.alert; anchors.bottom: parent.bottom }
            Item {
                width: 1920; height: 460; scale: aw.k; anchors.centerIn: parent
                Title {
                    text: "警報"; size: 230; color: Look.alert; mid: 700; base: 260
                    SequentialAnimation on opacity {      // one slow pulse every two seconds, safe for people sensitive to flashes
                        running: Look.motion; loops: Animation.Infinite
                        NumberAnimation { to: 0.6; duration: 1000 }
                        NumberAnimation { to: 1; duration: 1000 }
                    }
                }
                Word { text: aw.a.title || aw.a.text || ""; size: 62; color: Look.ink; font.letterSpacing: 4; mid: 700; base: 364 }
                Code {
                    x: 1090; y: 92; scale: 1.25; transformOrigin: Item.TopLeft; tint: Look.alert; number: aw.a.code || ""
                    rows: [["FILE", aw.a.file || ""], ["EXTENSION", aw.a.unit || ""], ["EX_MODE", "ALARM"], ["PRIORITY", aw.a.level || "2"]]
                }
                Pressed { visible: keys.length > 0; red: true; x: 1886 - width; y: 366 }
            }
        }
    }
    LazyLoader {
        active: root.power !== ""
        PanelWindow {
            screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-vote"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: Look.bg
            Vote {
                anchors.fill: parent; kind: root.power
                Component.onCompleted: root.vote = this
                Component.onDestruction: root.vote = null
                onClosed: root.power = ""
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
                    anchors.centerIn: parent; spacing: 26
                    scale: Math.min(1, (kw.width - 60) / width, (kw.height - 60) / height)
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
                    Column {
                        spacing: 6; anchors.horizontalCenter: parent.horizontalCenter
                        Repeater {
                            model: ["記憶 memory     描画 graphics     記録 disk work     演算 processor     green: calm     orange: busy     red: at its limit",
                                    "待機中 waiting     稼働中 at work     限界 at the limit: the share of the processor that this program takes",
                                    "SHIELD: firewall, updates, Tor     PILOT: your typing     UNIT: the processor     SYNC: 100 = no program had to wait for the processor"]
                            Word { required property string modelData; text: modelData; size: 24; color: Look.line; anchors.horizontalCenter: parent.horizontalCenter }
                        }
                    }
                    Word { text: "Press any key to close"; size: 24; opacity: 0.7 }
                }
            }
        }
    }
}
