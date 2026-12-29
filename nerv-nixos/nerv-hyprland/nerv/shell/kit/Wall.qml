import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// The desktop wall. Every shape and every number is a real reading from Sense.
Item {
    id: w
    property bool covered: false          // windows are on top: everything stays, but darker (nerv-ctl behind) and drawn less often
    property bool hidden: false           // nothing of the wall can be seen: nothing is drawn again
    property bool full: true              // false on second monitors: the name and the clock only
    readonly property bool move: Look.motion && !covered && !hidden && !Sense.onBattery
    readonly property bool tall: height > width
    readonly property real cx: tall ? 540 : 960          // the middle of the MAGI; the lock screen glides here
    readonly property real cy: tall ? 790 : 455

    property bool red: s.alarms.length > 0          // an alarm runs, also when you minimized or ignored it
    property bool big: false                        // a large alarm is on the screen
    // Every thing with a problem has its own place for a tag, so two tags never meet. The rest of the room steps back.
    readonly property var tags: s.tags || ({})
    readonly property bool soft: (s.warnings || []).length > 0
    readonly property real rest: big ? 0.3 : red ? 0.45 : soft ? 0.65 : 1
    function shine(key) { return tags[key] ? 1 : rest }
    function hue(key) { const t = tags[key]; return !t ? Look.line : t.alarm ? Look.alert : t.red ? Look.bad : Look.warn }

    property var s: Sense.s
    property var task: Sense.task
    property var net: Sense.net
    property var heat: Sense.heat
    property var fan: Sense.fan
    property var pilot: Sense.pilot
    property var unit: Sense.unit
    property double drawn: 0
    // Red breathes slowly, about once in two seconds. It moves in the same steps as the graph:
    // a free animation would draw the whole wall 60 times a second, and so keep a slow computer red.
    property int beat: 0
    // At the limit, the computer has better things to do than to draw: one picture a second, and nothing breathes.
    readonly property bool strained: s.magi.indexOf("full") >= 0
    // Behind a terminal the wall steps back while you type, and comes back soon after the last key.
    property bool typing: false
    Timer { id: quiet; interval: 500; onTriggered: w.typing = false }
    function listen() { if (covered && !hidden && Look.motion && Sense.pilot[Sense.pilot.length - 1] > 0) { typing = true; quiet.restart() } }
    readonly property real glow: move && !strained ? 0.8 + 0.2 * Math.cos(beat * Math.PI / 5) : 1
    function refresh() { if (!hidden) { s = Sense.s; task = Sense.task; net = Sense.net; heat = Sense.heat; fan = Sense.fan } }
    function graph() {
        // Behind windows two steps a second are enough.
        const now = Date.now();
        if (hidden || !full || now - drawn < (strained ? 950 : covered ? 450 : 0)) return;
        drawn = now; pilot = even(Sense.pilot); unit = even(Sense.unit); beat++;
    }
    // Round off the steps between two readings.
    function even(d) {
        return d.map((v, i) => { let a = 0, n = 0; for (let k = -3; k <= 3; k++) if (d[i + k] !== undefined) { a += d[i + k] * (4 - Math.abs(k)); n += 4 - Math.abs(k) } return a / n });
    }
    onHiddenChanged: { refresh(); graph() }
    onCoveredChanged: refresh()
    Connections { target: Sense; function onSChanged() { w.refresh() } function onTaskChanged() { w.refresh() } function onTickChanged() { w.listen(); w.graph() } }

    readonly property string own: task ? task.load : "low"
    readonly property color mark: own === "low" ? Look.ok : own === "high" ? Look.warn : Look.bad
    // What one block shows. A red failure comes first, then the load, then a yellow failure.
    readonly property var words: ({ growth: "増殖", amnesia: "喪失", corruption: "破損", betrayal: "否定", meltdown: "過熱", runaway: "暴走" })
    function block(i, word) {
        const l = s.magi[i], f = s.faults ? s.faults[i] : null, use = s.load ? [s.load.mem, s.load.gpu, s.load.cpu][i] : 0, line = s.waits ? s.waits[i] : 0;
        if (f && words[f.kind] && (f.red || l === "low")) return { text: Look.tr(words[f.kind]), level: f.red ? "full" : "high", cells: { kind: f.kind, much: f.much, yellow: 0, red: 0 } };
        const part = (a, b, x) => Math.max(0, Math.min(1, (x - a) / (b - a))), [low, high] = (s.limits ? s.limits[i] : [75, 90]).map(v => v / 100);
        // Yellow grows up to the red limit. Red grows from there, or with the time that programs wait (1 = the limit).
        const yellow = l === "low" ? 0 : l === "full" ? 1 : 0.12 + 0.88 * part(low, high, use), red = l === "full" ? Math.max(0.25, part(high, 1, use), part(0.5, 2.5, line)) : 0;
        return { text: Look.tr(word), level: l, cells: { kind: "load", much: 0, yellow: Math.round(yellow * 50) / 50, red: Math.round(red * 50) / 50 } };
    }
    component Label: Word { size: 24; font.letterSpacing: 2 }
    // A group of cells with its name. With a problem, cells, name and one large value stand in one frame.
    component Group: Item {
        id: g
        property string key: ""
        property string name: ""
        property real base: 0
        property real high: 96
        readonly property var t: w.tags[key] || null
        readonly property color tint: w.hue(key)
        opacity: w.shine(key)
        Rectangle { visible: !!g.t; x: -22; y: g.base - 28; width: 490; height: g.high; color: Look.bg; border { color: g.tint; width: 3 } }
        Rectangle { visible: !!g.t; x: 344; y: g.base - 28; width: 124; height: g.high; color: g.t && g.t.red ? g.tint : "transparent"; border { color: g.tint; width: 3 } }
        Word { visible: !!g.t; mid: 406; base: g.base + g.high / 2 - 18; size: 46; font.weight: Font.Bold; color: g.t && g.t.red ? Look.bg : g.tint; text: g.t ? g.t.value : "" }
        Word { visible: !!g.t; mid: 406; base: g.base + g.high / 2 + 6; size: 21; font.weight: Font.Bold; color: g.t && g.t.red ? Look.bg : Look.ink; text: g.t ? g.t.sub : "" }
        Label { id: title; text: g.name; base: g.base; color: g.t ? g.tint : Look.line }
        Label { visible: !!g.t; x: title.width + 14; width: 330 - x; elide: Text.ElideRight; base: g.base; color: g.tint; text: g.t ? g.t.note.toUpperCase() : "" }
    }
    // The tag of a thing that is one picture, with a line to it. Behind a window the rows at the bottom speak instead.
    component Flag: Item {
        id: fl
        property string key: ""
        property var line: []
        readonly property var t: w.tags[key] || null
        readonly property color tint: w.hue(key)
        visible: !!t && !w.covered
        width: 250; height: 78; scale: w.tall ? 0.9 : 1; transformOrigin: Item.TopLeft
        Poly { visible: !w.tall; points: Geo.pts(fl.line); stroke: fl.tint; line: 3 }
        Rectangle { anchors.fill: parent; color: fl.t && fl.t.red ? fl.tint : Look.bg; border { color: fl.tint; width: 3 } }
        Word { x: 16; width: 220; elide: Text.ElideRight; base: 25; size: 21; font.weight: Font.Bold; color: fl.t && fl.t.red ? Look.bg : Look.ink; text: fl.t ? fl.t.name : "" }
        Word { x: 16; width: 220; base: 67; size: 44; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20; font.weight: Font.Bold; color: fl.t && fl.t.red ? Look.bg : fl.tint; text: fl.t ? fl.t.value : "" }
    }

    Rectangle { anchors.fill: parent; color: Look.bg }
    Item {
        anchors.fill: parent
        opacity: !w.covered ? 1 : w.typing ? Math.min(Look.typing, Look.behind) : Look.behind
        Behavior on opacity { enabled: Look.motion; NumberAnimation { duration: !w.covered ? 240 : w.typing ? 300 : 900; easing.type: Easing.InOutQuad } }
        Backdrop { anchors.fill: parent }
        Item {
            id: page
            width: w.tall ? 1080 : 1920; height: w.tall ? 1920 : 1080
            anchors.centerIn: parent
            scale: Math.min(w.width / width, w.height / height)
            Item {
                visible: w.full
                Magi {
                    x: w.cx - 435 * scale; y: w.cy - 332 * scale; scale: 0.95; transformOrigin: Item.TopLeft
                    live: w.move; asleep: w.hidden || !w.full
                    pause: w.covered ? 450 : w.strained ? 200 : 66      // 15 pictures a second, 5 when programs already wait
                    dims: ["memory", "graphics", "cores"].map((k, i) => w.s.magi[i] !== "low" || blocks[i].level !== "low" ? 1 : w.rest); far: w.rest
                    title: w.red ? Look.tr("警報") : w.soft ? Look.tr("注意") : "MAGI"; tint: w.red ? Look.alert : w.soft ? Look.warn : Look.line
                    blocks: ["記憶", w.s.gpuKind === "graphics" && !(w.tags.graphics && w.tags.graphics.name === "DRIVE WAITS") ? "描画" : "記録", "演算"].map((t, i) => {
                        return w.block(i, t);
                    })
                }
                Item {      // the main task
                    visible: w.task !== null
                    opacity: Math.min(1, w.rest + 0.1)
                    // Behind windows it moves away from the first lines of a terminal, to the free place beside BALTHASAR.
                    x: w.covered && !w.tall ? 1190 : 70; y: w.tall ? (w.covered ? 250 : 90) : (w.covered ? 110 : 120)
                    scale: w.covered ? 0.8 : 1; transformOrigin: Item.TopLeft
                    Code {
                        number: w.task ? w.task.code : ""; tint: w.mark; type: w.move
                        wide: !w.tall && (w.covered || w.tags.memory) ? 370 : 460      // beside BALTHASAR it must end before NETWORK
                        rows: w.task ? [["FILE", w.task.file], ["EXTENSION", w.task.memory], ["EX_MODE", w.task.mode], ["PRIORITY", w.task.priority]] : []
                    }
                    Tag { x: 4; y: 232; tint: w.mark; text: Look.tr(w.task && w.task.other ? "背景" : ({ low: "待機中", high: "稼働中", full: "限界" })[w.own]) }
                }
                Item {      // left column
                    x: 70; y: w.tall ? 710 : 0
                    Group {
                        key: "cores"; name: "CORES"; base: 490; high: 120
                        Cluster { y: 502; modes: w.s.threads; small: true; loud: !!parent.t && !parent.t.note; work: parent.tint; glow: w.glow }
                    }
                    Group {
                        key: "services"; name: "SERVICES"; base: 626
                        Cluster { y: 638; modes: w.s.services; fault: Look.warn; glow: w.glow }
                    }
                    Group {
                        key: "shield"; name: "SHIELD"; base: 736
                        Cluster { y: 748; modes: w.s.shield; fault: Look.warn; glow: w.glow }
                    }
                }
                Item {      // right column
                    x: w.tall ? 706 : 1540; y: w.tall ? 1054 : 0
                    Item {
                        opacity: w.shine("network")
                        Label { text: "NETWORK"; base: 146; color: w.hue("network") }
                        Poly { visible: !!w.tags.network; points: Geo.pts([0, 180, 304, 180, 304, 236, 0, 236]); stroke: w.hue("network"); stripe: w.hue("network"); step: 24 }
                        Repeater {
                            model: w.tags.network ? 0 : 14
                            Rectangle {
                                required property int index
                                color: Look.info; opacity: 0.85; width: 14; x: index * 22
                                height: 4 + 76 * (w.net[index] || 0); y: 236 - height
                            }
                        }
                    }
                    Item {
                        opacity: w.shine("disk")
                        Label { text: "DISKS"; base: 300; color: w.hue("disk") }
                        Repeater {
                            model: w.s.disks.length
                            Item {
                                id: d
                                required property int index
                                readonly property var disk: w.s.disks[index] || ({ name: "", use: 0 })
                                readonly property var wrong: [w.s.alarms, w.s.warnings].map(l => (l || []).some(a => a.id.replace("soft ", "") === "disk " + d.disk.name))
                                readonly property bool high: wrong[0] || wrong[1]
                                readonly property color tint: wrong[0] ? Look.alert : wrong[1] ? Look.warn : Look.line
                                y: 316 + index * 34
                                Poly { points: Geo.pts([0, 0, 304, 0, 304, 20, 0, 20]); stroke: Qt.alpha(d.tint, 0.6) }
                                Poly { points: Geo.pts([0, 0, 304 * d.disk.use, 0, 304 * d.disk.use, 20, 0, 20]); fill: d.high ? "transparent" : Look.line; stripe: d.high ? d.tint : "transparent" }
                                Label { visible: d.high && w.covered; size: 20; color: d.tint; text: d.disk.name; x: -8 - width; base: 17 }
                            }
                        }
                    }
                    Item {
                        id: hot
                        visible: w.s.heat !== null && w.s.heat !== undefined
                        opacity: w.shine("heat")
                        readonly property bool blows: w.s.fan !== null && w.s.fan !== undefined
                        readonly property color tint: w.tags.heat ? w.hue("heat") : Look.num
                        Label { text: "HEAT"; base: 440; color: hot.tint }
                        Label { visible: hot.blows; text: "FAN"; base: 440; x: 304 - width; color: Look.info }
                        Plot {
                            y: 452; width: 304; height: 112; columns: 6; rows: 1
                            curves: (hot.blows ? [{ data: w.fan, color: Look.info, dashed: Look.look === "amber" }] : []).concat([{ data: w.heat, color: hot.tint }])
                        }
                    }
                }
                Flag { key: "memory"; x: w.tall ? 80 : 500; y: w.tall ? 485 : 150; line: [250, 42, 279, 42] }
                Flag { key: "graphics"; x: w.tall ? 166 : 586; y: w.tall ? 1090 : 764; line: [125, 0, 125, -22] }
                Flag { key: "network"; x: w.tall ? 48 : 1270; y: w.tall ? 1521 : 166; line: [250, 42, 270, 42] }
                Flag { key: "disk"; x: w.tall ? 284 : 1270; y: w.tall ? 1521 : 284; line: [250, 42, 270, 42] }
                Flag { key: "heat"; x: w.tall ? 48 : 1270; y: w.tall ? 1597 : 396; line: [250, 74, 270, 74] }
                Flag { key: "battery"; x: w.tall ? 284 : 1270; y: w.tall ? 1597 : 62; line: [125, 0, 125, -18] }
                Item {      // the pilot and the machine
                    opacity: w.rest
                    x: 70; y: w.tall ? 1700 : 880
                    readonly property real wide: w.tall ? 940 : 1774
                    Row {
                        y: -30; spacing: 30
                        Row { visible: w.s.keys; spacing: 10; Rectangle { width: 34; height: 4; color: Look.num; anchors.verticalCenter: parent.verticalCenter } Word { text: "PILOT"; size: 19; font.letterSpacing: 2; color: Look.ink } }
                        Row {
                            spacing: 10
                            Row { spacing: 5; anchors.verticalCenter: parent.verticalCenter; Repeater { model: Look.look === "amber" ? 3 : 1; Rectangle { width: Look.look === "amber" ? 9 : 34; height: 4; color: Look.info } } }
                            Word { text: "UNIT"; size: 19; font.letterSpacing: 2; color: Look.ink }
                        }
                    }
                    Label { visible: w.s.sync !== null && w.s.sync !== undefined; size: 19; opacity: 0.75; text: visible ? "SYNC " + w.s.sync.toFixed(1) : ""; x: parent.wide - width; base: -8 }
                    Plot {
                        width: parent.wide; height: w.tall ? 130 : 150
                        curves: (w.s.keys ? [{ data: w.pilot, color: Look.num }] : []).concat([{ data: w.unit, color: Look.info, dashed: Look.look === "amber" }])
                    }
                }
            }
            Item {
                opacity: w.rest
                x: w.full ? (w.tall ? 706 : 1540) : page.width / 2 - 152; y: w.full ? (w.tall ? 100 : 590) : page.height / 2 - 75
                Title { text: w.s.host.toUpperCase(); size: 52; color: Look.ink; width: 304; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20; elide: Text.ElideRight; base: 50 }
                Clock { y: 74; width: 304; height: Look.clock === "cells" ? 118 : 76; seconds: Look.motion && !w.hidden && !Sense.onBattery }
            }
        }
    }
    Rectangle {      // the room is red as long as one alarm runs
        visible: w.red; anchors { fill: parent; topMargin: 50 * page.scale; leftMargin: 6 * page.scale; rightMargin: 6 * page.scale; bottomMargin: 6 * page.scale }
        color: "transparent"; border { color: Look.alert; width: 8 * page.scale }
    }
    Crt { anchors.fill: parent; opacity: w.covered ? 0.5 : 1 }
}
