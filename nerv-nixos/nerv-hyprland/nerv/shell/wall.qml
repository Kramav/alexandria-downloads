import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.kit
import "kit/Geo.js" as Geo

// The wall, the alarms, the power vote and the key sheet. One program, started by nerv-shell.service.
ShellRoot {
    id: root
    property bool keys: false
    property var binds: []
    property string power: ""           // the running power vote
    property var vote: null
    readonly property real barHeight: 44

    // Messages wait while the vote is on screen.
    function quiet(on) { Quickshell.execDetached(["swaync-client", on ? "--inhibitor-add" : "--inhibitor-remove", "nerv-vote"]) }
    onPowerChanged: quiet(power !== "")
    Component.onCompleted: quiet(false)

    // ---------- alarms (red) and warnings (yellow) ----------
    // Large alarms stand in a ring, one on the screen at a time. Minimized ones are red rows at the bottom, in the order
    // of minimizing. Ignored ones are gone from the screen, but the wall stays red. Warnings are tags on the wall, and
    // yellow rows when windows cover the wall.
    property var events: []                     // reports from other programs, with an end: {id, kind, ends, ...}
    property var place: ({})                    // of each alarm: large, small or gone
    property var order: []                      // minimized alarms, the newest last
    property var hidden: []                     // warnings that you took away with Super+I
    property string cur: ""                     // the alarm on the screen
    property real rest: 0                       // seconds until it minimizes itself
    property real guard: 0                      // seconds in which Return still belongs to your program
    readonly property var list: Sense.s.alarms.concat(events.filter(e => e.kind === "band"))
    readonly property var ring: list.filter(a => place[a.id] === "large")
    readonly property var small: order.filter(id => place[id] === "small" && list.some(a => a.id === id))
    readonly property var soft: Sense.s.warnings.concat(events.filter(e => e.kind !== "band")).filter(a => hidden.indexOf(a.id) < 0)
    readonly property var rows: soft.filter(a => cleared.indexOf(a.id) >= 0).map(a => a.id)
    readonly property var alarm: ring.find(a => a.id === cur) || null
    readonly property bool shows: ring.length > 0 && power === "" && !keys
    function find(id) { return list.find(a => a.id === id) || soft.find(a => a.id === id) || null }
    // What Super+A does when no large alarm is there, and which row Super+I takes away.
    readonly property string aim: small.concat([]).reverse().concat(rows.concat([]).reverse()).find(id => { const a = find(id); return a && a.act }) || ""
    readonly property string last: small.length ? small[small.length - 1] : rows.length ? rows[rows.length - 1] : ""

    onListChanged: {
        const next = {}, came = list.filter(a => !place[a.id]);
        list.forEach(a => next[a.id] = place[a.id] || "large");
        const gone = Object.keys(place).some(id => !next[id]);
        if (!came.length && !gone) return;
        place = next; order = order.filter(id => next[id] === "small");
        if (came.length) { sharing.running = true; if (Look.sound) Quickshell.execDetached(["nerv-sound"]) }
        const big = list.filter(a => next[a.id] === "large");      // "ring" may still be the one before
        if (!big.some(a => a.id === cur)) { old = null; go(big.length ? big[0].id : "", true) }
    }
    // Shows this alarm. fresh: you did not ask for it, so Return first belongs to your program for five seconds.
    function go(id, fresh) { cur = id; rest = 15; if (fresh) guard = 5; arm() }

    // One clock for all motion: 0 to 1.
    property var old: null                      // the alarm that leaves
    property string how: ""                     // go, minimize or ignore
    property int dir: 1
    property real p: 1
    NumberAnimation { id: motion; target: root; property: "p"; from: 0; to: 1; onFinished: root.old = null }
    function move(a, kind, way) {
        how = kind; dir = way; old = Look.motion ? a : null;
        if (Look.motion) { motion.duration = kind === "ignore" ? 800 : 520; motion.restart() } else { motion.stop(); p = 1 }
    }
    function answer(kind, self) {
        const a = alarm, i = ring.indexOf(a);
        if (!a) return;
        const next = ring.length > 1 ? ring[(i + 1) % ring.length].id : "";
        log(a, "critical");
        move(a, kind, 1);
        if (kind === "minimize") order = order.concat([a.id]);
        place = Object.assign({}, place, { [a.id]: kind === "minimize" ? "small" : "gone" });
        go(next, self);
    }
    function turn(way) {
        if (ring.length < 2 || old && p < 0.6) return;
        const i = ring.indexOf(alarm); move(alarm, "go", way);
        go(ring[(i + way + ring.length) % ring.length].id, false);
    }
    function open(id) { order = order.filter(x => x !== id); place = Object.assign({}, place, { [id]: "large" }); old = null; guard = 0; go(id, false) }
    Timer {
        interval: 125; repeat: true; running: root.shows
        onTriggered: { root.guard = Math.max(0, root.guard - 0.125); root.rest -= 0.125; if (root.rest <= 0) root.answer("minimize", true) }
    }
    // The Return key is on only while it can answer. Hyprland also switches it off by itself (hyprland.lua).
    readonly property bool returns: shows && guard <= 0
    onReturnsChanged: arm()
    function arm() { Quickshell.execDetached(["hyprctl", "eval", "nerv_return(" + (returns ? Math.ceil(rest) + 1 : 0) + ")"]) }

    // Other people may see the screen. Then the rows of warnings wait, and an alarm names no program.
    property bool shared: true
    property var cleared: []                    // warnings that may be shown by name
    readonly property string names: soft.map(a => a.id).join()
    onNamesChanged: { cleared = cleared.filter(id => soft.some(a => a.id === id)); sharing.running = true }
    Connections { target: Sense; function onSChanged() { if (root.hidden.some(id => !Sense.s.warnings.some(a => a.id === id))) root.hidden = root.hidden.filter(id => Sense.s.warnings.some(a => a.id === id)) } }
    Process {
        id: sharing; command: ["nerv-sense", "--shared"]
        onExited: code => {
            root.shared = code === 0;
            if (root.shared) { root.cleared = []; return }
            root.soft.forEach(a => { if (root.cleared.indexOf(a.id) < 0 && a.act && a.id.indexOf("load ") && a.id.indexOf("soft ")) root.log(a, "low") });
            root.cleared = root.soft.map(a => a.id);
        }
    }
    Timer { interval: 5000; repeat: true; running: root.soft.length > 0 || root.ring.length > 0; onTriggered: sharing.running = true }
    // Only for the list of messages: swaync.json shows no pop-up for this category.
    function log(a, how) { Quickshell.execDetached(["notify-send", "-u", how, "-a", "NERV", "-c", "nerv.log", a.text || a.title]) }
    // A report of another program is old news after a while.
    Timer { interval: 1000; repeat: true; running: root.events.length > 0; onTriggered: { const now = Date.now(); if (root.events.some(e => e.ends < now)) root.events = root.events.filter(e => e.ends >= now) } }
    // A call of SEELE needs the whole screen: the rows wait until it ends. A large alarm still comes at once.
    property bool call: false
    Connections { target: Hyprland; function onRawEvent(e) { if (e.data === "seele-call") root.call = e.name === "openlayer" } }
    function advice(a) { return !a ? "" : shared && a.act && a.act[0] === "close" ? "CLOSE THE PROGRAM" : a.advice || "" }

    IpcHandler {
        target: "nerv"
        function keys(): void { binds.running = true; root.keys = !root.keys }
        function event(json: string): void { try { const a = JSON.parse(json); if (a.id && a.text) { a.ends = Date.now() + (a.kind === "band" ? 60000 : 10000); root.events = root.events.filter(e => e.id !== a.id).concat([a]) } } catch (e) {} }
        // The advised action: of the large alarm, else of the newest row.
        function act(): void {
            const big = root.alarm, a = big || root.find(root.aim);
            if (!a || !a.act) { Quickshell.execDetached(["notify-send", "-u", "low", "-a", "NERV", "No action is waiting"]); return }
            Quickshell.execDetached(["nerv-act"].concat(a.act));
            if (big) root.answer("minimize", false);
        }
        function minimize(): void { if (root.returns) root.answer("minimize", false) }
        function ignore(): void {
            if (root.shows) root.answer("ignore", false);
            else if (root.small.length) root.place = Object.assign({}, root.place, { [root.last]: "gone" });
            else if (root.last) root.hidden = root.hidden.concat([root.last]);
        }
        function next(): void { root.turn(1) }
        function before(): void { root.turn(-1) }
        function power(kind: string): string {
            if (["off", "restart", "sleep"].indexOf(kind) < 0) return "unknown";
            root.keys = false; if (!root.power) root.power = kind;
            return "voting";
        }
        function state(): string {
            return JSON.stringify({ look: Look.look, frame: "" + Look.line, clock: Look.clock, script: Look.chinese ? "chinese" : "japanese", lines: Look.crt, motion: Look.motion, glass: Look.glass, behind: Look.behind, typing: Look.typing, alarm: root.alarm ? root.alarm.text : "", kind: root.alarm ? "band" : "", advice: root.advice(root.alarm), ring: root.ring.map(a => a.id), small: root.small, red: root.list.length > 0, rows: root.rows, warnings: root.soft.map(a => a.id), call: root.call, waiting: root.soft.length - root.rows.length, tags: Sense.s.tags, guard: root.guard, returns: root.returns, keys: root.keys,
                task: Sense.task, magi: Sense.s.magi, faults: (Sense.s.faults || []).map(f => f ? f.kind : ""), sync: Sense.s.sync, pilot: Math.max(...Sense.pilot) * 10, vote: root.vote ? root.vote.state() : null })
        }
    }
    Process {
        id: binds; command: ["hyprctl", "binds", "-j"]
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
                red: root.list.length > 0; big: root.shows
                full: Quickshell.screens[0] === win.modelData && root.power === ""      // never two MAGI at once
                covered: win.space ? win.space.toplevels.values.length > 0 : false
                hidden: covered && (!Look.glass || win.space.hasFullscreen) || root.power !== ""
            }
        }
    }

    // The rows at the bottom. Windows get shorter for them, so they never hide the last line of a terminal.
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: rw
            required property var modelData
            readonly property real k: Math.min(modelData.width / 1920, modelData.height / 1080)
            readonly property var mon: Hyprland.monitorFor(modelData)
            readonly property bool covered: mon && mon.activeWorkspace ? mon.activeWorkspace.toplevels.values.length > 0 : false
            // At most the two newest warnings: many rows would take the room of your windows. The first row counts the others.
            readonly property var yellow: covered ? root.rows : root.rows.filter(id => id.indexOf("event ") === 0)
            readonly property var ids: root.call ? [] : root.small.slice(-6).concat(yellow.slice(-2))
            screen: modelData
            visible: ids.length > 0 && root.power === ""
            anchors { bottom: true; left: true; right: true }
            implicitHeight: 540 * k
            exclusionMode: ExclusionMode.Normal; exclusiveZone: Math.round(ids.length * 60 * k)
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "nerv-rows"
            color: "transparent"
            mask: Region { item: solid }
            Item { id: solid; width: parent.width; height: rw.ids.length * 60 * rw.k; anchors.bottom: parent.bottom }
            Item {
                width: rw.width / rw.k; height: 540; scale: rw.k; transformOrigin: Item.TopLeft
                Repeater {
                    model: ScriptModel { values: rw.ids }
                    Notice {
                        required property string modelData
                        required property int index
                        readonly property bool falls: root.old !== null && root.how === "minimize" && root.old.id === modelData
                        width: parent.width; y: 540 - (rw.ids.length - index) * 60 + 2
                        Behavior on y { enabled: Look.motion; NumberAnimation { duration: 460; easing.type: Easing.OutCubic } }
                        opacity: falls ? 0 : 1
                        a: root.find(modelData); alarm: root.small.indexOf(modelData) >= 0
                        act: modelData === root.aim && !root.ring.length ? root.advice(a) : ""
                        hides: modelData === root.last && !root.ring.length
                        more: rw.yellow.length > 2 && modelData === rw.yellow[rw.yellow.length - 2] ? rw.yellow.length - 2 : 0
                        onClicked: root.open(modelData)
                    }
                }
            }
        }
    }
    // The large alarm. The window is as large as the screen, because a banner falls to its row or flies away; only the banner takes clicks.
    Variants {
        model: root.shows || root.old !== null && root.p < 1 ? Quickshell.screens : []
        PanelWindow {
            id: aw
            required property var modelData
            readonly property real k: Math.min(modelData.width / 1920, modelData.height / 1080)
            readonly property real wide: width / k
            readonly property real mid: height / k / 2 - 165
            readonly property real e: 1 - Math.pow(1 - root.p, 3)                    // fast, then slow
            readonly property int at: root.ring.indexOf(root.alarm)
            // An ignored alarm flies away first. The next one comes when there is room.
            readonly property real came: root.old === null ? 1 : root.how === "ignore" ? 1 - Math.pow(1 - Math.max(0, (root.p - 0.45) / 0.55), 3) : e
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-alarm"
            color: "transparent"
            mask: Region { item: root.shows ? band : none }
            Item { id: none }
            Item { id: band; width: parent.width; y: aw.mid * aw.k; height: 330 * aw.k }
            component Peek: Item {
                id: pk
                property var a: null
                property bool after: true
                property string press: ""
                visible: a !== null && aw.came > 0
                width: 80; height: 330; y: aw.mid; x: after ? aw.wide - 80 * aw.came : -80 + 80 * aw.came
                Rectangle { anchors.fill: parent; color: Look.alert }
                Rectangle { x: pk.after ? 0 : 72; width: 8; height: 330; color: Look.bg }
                Column {
                    anchors.centerIn: parent; anchors.horizontalCenterOffset: pk.after ? 4 : -4; rotation: pk.after ? 90 : -90
                    Word { text: pk.a ? pk.a.title || pk.a.text : ""; width: 310; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 16; elide: Text.ElideRight; size: 30; font.weight: Font.Bold; font.letterSpacing: 2; color: Look.bg }
                    Word { text: pk.press; width: 310; horizontalAlignment: Text.AlignHCenter; size: 20; font.weight: Font.Bold; font.letterSpacing: 2; color: Look.bg }
                }
                MouseArea { anchors.fill: parent; onClicked: root.turn(pk.after ? 1 : -1) }
            }
            Item {
                width: aw.wide; height: aw.height / aw.k; scale: aw.k; transformOrigin: Item.TopLeft; clip: true
                Item {      // turning the ring: the one before leaves as the next one comes
                    visible: root.old !== null && root.how === "go"
                    x: -aw.wide * root.dir * aw.e; y: aw.mid
                    Face { x: (aw.wide - 1920) / 2; a: root.old; wide: aw.wide; hush: root.shared; rest: 1 }
                }
                Item {
                    visible: root.alarm !== null
                    x: root.old === null ? 0 : aw.wide * root.dir * (1 - aw.came); y: aw.mid
                    Face {
                        x: (aw.wide - 1920) / 2; a: root.alarm; wide: aw.wide; count: root.ring.length; at: aw.at
                        guard: Math.ceil(root.guard); rest: root.rest / 15; hush: root.shared
                        onDid: what => { if (what === "act") Quickshell.execDetached(["nerv-act"].concat(root.alarm.act)); root.answer(what === "ignore" ? "ignore" : "minimize", false) }
                    }
                }
                Peek { a: root.ring.length > 1 ? root.ring[(aw.at + 1) % root.ring.length] : null; press: "SUPER+TAB" }
                Peek { after: false; a: root.ring.length > 2 ? root.ring[(aw.at - 1 + root.ring.length) % root.ring.length] : null; press: "SHIFT+SUPER+TAB" }
                Item {      // minimize: the banner falls into its row. ignore: it flies off the screen and pulls a tail behind it.
                    visible: root.old !== null && root.how !== "go"
                    readonly property bool falls: root.how === "minimize"
                    readonly property real row: aw.height / aw.k - 58 - 60 * (root.rows.length && aw.behind ? root.rows.length : 0)
                    x: falls ? 0 : -(aw.wide + 1100) * root.p * root.p
                    y: falls ? aw.mid + (row - aw.mid) * aw.e : aw.mid
                    opacity: falls ? 1 - 0.6 * aw.e : 1
                    transform: Scale { yScale: root.how === "minimize" ? 1 - 0.82 * aw.e : 1 }
                    Face { x: (aw.wide - 1920) / 2; a: root.old; wide: aw.wide; hush: root.shared; rest: 0 }
                    Repeater {
                        model: root.how === "ignore" ? [[40, 620, 6], [92, 980, 14], [150, 760, 8], [214, 1040, 12], [268, 540, 5]] : []
                        Rectangle { required property var modelData; required property int index; x: aw.wide; y: modelData[0]; width: modelData[1]; height: modelData[2]; color: Look.alert; opacity: 0.9 - index * 0.1 }
                    }
                }
            }
            readonly property var mon: Hyprland.monitorFor(modelData)
            readonly property bool behind: mon && mon.activeWorkspace ? mon.activeWorkspace.toplevels.values.length > 0 : false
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
                            model: [`${Look.tr("記憶")} memory     ${Look.tr("描画")} graphics     ${Look.tr("記録")} disk work     ${Look.tr("演算")} processor     ` + (Look.look === "amber" ? "dark: calm     striped: warning     white: at its limit" : "green: calm     yellow: warning     red: at its limit"),
                                    `${Look.tr("増殖")} a program fills the memory     ${Look.tr("喪失")} memory ran out     ${Look.tr("破損")} damaged files or drive     ${Look.tr("否定")} graphics chip restarted     ${Look.tr("過熱")} too hot     ${Look.tr("暴走")} a program runs wild`,
                                    `${Look.tr("待機中")} waiting     ${Look.tr("稼働中")} at work     ${Look.tr("限界")} at the limit: the share of the processor that this program takes     ${Look.tr("背景")} busiest program in the background`,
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
