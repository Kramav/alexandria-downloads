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
    readonly property real glow: move ? 0.8 + 0.2 * Math.cos(beat * Math.PI / 5) : 1
    function refresh() { if (!hidden) { s = Sense.s; task = Sense.task; net = Sense.net; heat = Sense.heat; fan = Sense.fan } }
    function graph() {
        // Behind windows two steps a second are enough.
        const now = Date.now();
        if (hidden || !full || covered && now - drawn < 450) return;
        drawn = now; pilot = soft(Sense.pilot); unit = soft(Sense.unit); beat++;
    }
    // Round off the steps between two readings.
    function soft(d) {
        return d.map((v, i) => { let a = 0, n = 0; for (let k = -3; k <= 3; k++) if (d[i + k] !== undefined) { a += d[i + k] * (4 - Math.abs(k)); n += 4 - Math.abs(k) } return a / n });
    }
    onHiddenChanged: { refresh(); graph() }
    onCoveredChanged: refresh()
    Connections { target: Sense; function onSChanged() { w.refresh() } function onTaskChanged() { w.refresh() } function onTickChanged() { w.graph() } }

    readonly property var paint: ({ low: Look.area, high: Look.line, full: Look.bad })
    readonly property string own: task ? task.load : "low"
    readonly property color mark: own === "low" ? Look.ok : own === "high" ? Look.line : Look.bad
    component Label: Word { size: 24; font.letterSpacing: 2 }

    Rectangle { anchors.fill: parent; color: Look.bg }
    Item {
        anchors.fill: parent
        opacity: w.covered ? Look.behind : 1
        Behavior on opacity { enabled: Look.motion; NumberAnimation { duration: 240 } }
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
                    live: w.move; glow: w.glow
                    blocks: ["記憶", w.s.gpuKind === "graphics" ? "描画" : "記録", "演算"].map((t, i) => {
                        const l = w.s.magi[i];
                        return { text: t, kanji: true, fill: w.paint[l], edge: l === "full" ? Look.bad : Look.line, pulse: l === "full" };
                    })
                }
                Item {      // the main task
                    visible: w.task !== null
                    // Behind windows it moves away from the first lines of a terminal, to the free place beside BALTHASAR.
                    x: w.covered && !w.tall ? 1190 : 70; y: w.tall ? (w.covered ? 250 : 90) : (w.covered ? 110 : 120)
                    scale: w.covered ? 0.8 : 1; transformOrigin: Item.TopLeft
                    Code {
                        number: w.task ? w.task.code : ""; tint: w.mark; type: w.move
                        wide: w.covered && !w.tall ? 370 : 460      // beside BALTHASAR it must end before NETWORK
                        rows: w.task ? [["FILE", w.task.file], ["EXTENSION", w.task.memory], ["EX_MODE", w.task.mode], ["PRIORITY", w.task.priority]] : []
                    }
                    Tag { x: 4; y: 232; tint: w.mark; text: ({ low: "待機中", high: "稼働中", full: "限界" })[w.own] }
                }
                Item {      // left column
                    x: 70; y: w.tall ? 710 : 0
                    Label { text: "CORES"; base: 490 }
                    Cluster { y: 502; modes: w.s.threads; small: true; glow: w.glow }
                    Label { id: sv; text: "SERVICES"; base: 626 }
                    Label { x: sv.width + 14; base: 626; width: 330; elide: Text.ElideRight; color: Look.bad; text: w.s.failed.join("  ").toUpperCase() }
                    Cluster { y: 638; modes: w.s.services; glow: w.glow }
                    Label { text: "SHIELD"; base: 736 }
                    Cluster { y: 748; modes: w.s.shield; glow: w.glow }
                }
                Item {      // right column
                    x: w.tall ? 706 : 1540; y: w.tall ? 1054 : 0
                    Label { text: "NETWORK"; base: 146 }
                    Repeater {
                        model: 14
                        Rectangle {
                            required property int index
                            color: Look.info; opacity: 0.85; width: 14; x: index * 22
                            height: 4 + 76 * (w.net[index] || 0); y: 236 - height
                        }
                    }
                    Label { text: "DISKS"; base: 300 }
                    Repeater {
                        model: w.s.disks.length
                        Item {
                            id: d
                            required property int index
                            readonly property var disk: w.s.disks[index] || ({ name: "", use: 0 })
                            readonly property bool high: disk.use > 0.9
                            y: 316 + index * 34
                            Poly { points: Geo.pts([0, 0, 304, 0, 304, 20, 0, 20]); stroke: Qt.alpha(d.high ? Look.warn : Look.line, 0.6) }
                            Poly { points: Geo.pts([0, 0, 304 * d.disk.use, 0, 304 * d.disk.use, 20, 0, 20]); fill: d.high ? "transparent" : Look.line; stripe: d.high ? Look.warn : "transparent" }
                            Label { visible: d.high; size: 20; color: Look.warn; text: d.disk.name; x: -8 - width; base: 17 }
                        }
                    }
                    Item {
                        id: hot
                        visible: w.s.heat !== null && w.s.heat !== undefined
                        readonly property bool blows: w.s.fan !== null && w.s.fan !== undefined
                        readonly property color tint: w.s.heat > 90 ? Look.bad : w.s.heat > 78 ? Look.warn : Look.num
                        Label { text: "HEAT"; base: 440; color: hot.tint }
                        Label { visible: hot.blows; text: "FAN"; base: 440; x: 304 - width; color: Look.info }
                        Plot {
                            y: 452; width: 304; height: 112; columns: 6; rows: 1
                            curves: (hot.blows ? [{ data: w.fan, color: Look.info, dashed: Look.look === "amber" }] : []).concat([{ data: w.heat, color: hot.tint }])
                        }
                    }
                }
                Item {      // the pilot and the machine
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
                x: w.full ? (w.tall ? 706 : 1540) : page.width / 2 - 152; y: w.full ? (w.tall ? 100 : 590) : page.height / 2 - 75
                Title { text: w.s.host.toUpperCase(); size: 52; color: Look.ink; width: 304; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20; elide: Text.ElideRight; base: 50 }
                Clock { y: 74; width: 304; height: Look.clock === "cells" ? 118 : 76; seconds: Look.motion && !w.hidden && !Sense.onBattery }
            }
        }
    }
    Crt { anchors.fill: parent; opacity: w.covered ? 0.5 : 1 }
}
