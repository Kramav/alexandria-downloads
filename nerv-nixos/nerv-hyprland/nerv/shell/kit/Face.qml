import QtQuick
import qs.kit
// One alarm. It is large in the middle first (near = 1), and then a band that lies over the bottom of the screen (near = 0). Nothing below it moves.
Item {
    id: f
    property var a: ({})
    property Page page: null
    property real near: 1
    property int count: 1                 // how many large alarms there are, and which one this is
    property int at: 0
    property int guard: 0                 // seconds in which Return still belongs to your program
    property bool hush: false             // others see the screen: name no program
    property string more: ""              // "SECOND TIME", or that it is still there
    property bool quiet: false            // a reminder: Return belongs to your program
    property var from: null               // where the line to it begins: [x, y, direction]
    signal did(string what)               // act, minimize or ignore
    readonly property real wide: page.wide
    readonly property real high: page.high
    function mix(a, b) { return a + (b - a) * near }
    function soft(x) { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x) }
    readonly property real big: Math.min(560, high * 0.47)
    readonly property real tall: mix(190, big)
    readonly property real y0: mix(high - 190, page.roof + (high - page.roof) / 2 - big / 2)
    readonly property real bar: mix(26, 48)
    readonly property real mid: bar + (tall - bar) / 2
    readonly property bool narrow: wide < 1500
    readonly property real bx: mix(250, narrow ? 40 : 500)
    readonly property string text: !a ? "" : hush && a.who ? (a.line || "").split(a.who.toUpperCase()).join("A PROGRAM") : a.line || a.text || ""
    // The line from the thing on the wall that is wrong.
    Item {
        visible: !!f.from && (f.from[1] < f.y0 - 40 || f.from[1] > f.y0 + f.tall + 40)
        readonly property real ax: f.from ? f.from[0] : 0
        readonly property real ay: f.from ? f.from[1] : 0
        readonly property real bend: ax + 24 * (f.from ? f.from[2] : 0)
        readonly property real to: ay < f.y0 ? f.y0 : f.y0 + f.tall
        Rectangle { x: Math.min(parent.ax, parent.bend); y: parent.ay; width: Math.abs(parent.bend - parent.ax); height: 1.6; color: Look.alert }
        Rectangle { x: parent.bend; y: Math.min(parent.ay, parent.to); width: 1.6; height: Math.abs(parent.to - parent.ay); color: Look.alert }
    }
    Item {
        id: body
        y: f.y0; width: f.wide; height: f.tall
        Rectangle { anchors.fill: parent; color: Look.bg }
        Rectangle {
            width: parent.width; height: f.bar; color: Look.alert; opacity: blink.on || f.near < 0.1 ? 1 : 0.5
            Timer { id: blink; property bool on: true; interval: on ? 800 : 400; repeat: true; running: Look.motion && f.visible && f.near > 0.02; onTriggered: on = !on }
        }
        Rectangle { y: f.tall - 2; width: parent.width; height: 2; color: Look.alert }
        Mono { id: left; x: 24; base: f.bar / 2 + size * 0.36; size: f.mix(18, 30); font.weight: Font.DemiBold; color: Look.bg; text: "ALARM" + (f.more ? "   " + f.more : "") }
        Mono { x: f.wide - 24 - width; base: f.bar / 2 + size * 0.36; size: f.mix(18, 30); font.weight: Font.DemiBold; color: Look.bg; text: "PRIORITY " + (f.a ? f.a.level || "2" : "2") + "   CODE " + (f.a ? f.a.code || "" : "") }
        Title { x: f.narrow ? f.mix(20, 40) : 20; base: f.bar + size * 1.02 + f.mix(4, 12); size: f.mix(96, f.narrow ? 100 : 220); text: Look.tr("警報"); color: Look.alert; opacity: f.narrow ? f.soft(1 - f.near * 5) : 1 }
        Word { id: title; x: f.bx; base: f.bar + f.mix(58, 112); size: f.mix(52, 112); text: f.a ? f.a.title || f.a.text || "" : ""; color: Look.ink }
        // The reading as a row of cells, or one cell for each thing that happened.
        Row {
            x: f.bx; y: f.bar + f.mix(80, 142); spacing: 2
            readonly property bool counts: !!f.a && f.a.m !== undefined
            Repeater {
                model: parent.counts ? Math.min(20, f.a.m) : f.a && f.a.u !== undefined ? 44 : 0
                Rectangle {
                    required property int index
                    readonly property bool lit: parent.counts || index < Math.max(1, Math.round(f.a.u * 44))
                    height: f.mix(16, 30); width: parent.counts ? height * 2.2 : f.mix(5.5, 13) - 2; color: lit ? Look.alert : Look.ink; opacity: lit ? 1 : 0.22
                }
            }
        }
        Mono { x: f.bx; base: f.bar + f.mix(80, 142) + f.mix(16, 30) + f.mix(24, 40); width: f.mix(f.narrow ? f.wide - 420 - f.bx - 24 : 860, f.wide - f.bx - (f.narrow ? 40 : 640)); wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; size: f.mix(19, 28); text: f.text; color: Qt.tint(Look.alert, Qt.rgba(1, 1, 1, 0.45)) }
        Column {
            x: f.mix(f.wide - (f.narrow ? 420 : 790), f.bx); y: f.bar + f.mix(24, Math.min(262, f.tall - f.bar - 150)); spacing: 8
            opacity: f.narrow ? f.soft(Math.abs(f.near * 2 - 1) * 4 - 3) : 1      // on a narrow screen their way crosses the text
            Key { visible: !!(f.a && f.a.act); press: "SUPER+A"; word: f.a && f.a.act && f.a.act[0] !== "solve" ? "Do it" : "Solve"; tall: f.mix(26, 34); onClicked: f.did("act") }
            Key { visible: !f.quiet; press: f.guard > 0 ? "IN " + f.guard : "RETURN"; off: f.guard > 0; word: "Minimize"; tall: f.mix(26, 34); onClicked: f.did("minimize") }
            Key { press: "SUPER+I"; word: "Ignore"; tall: f.mix(26, 34); onClicked: f.did("ignore") }
        }
        Picture {
            readonly property string id: f.a ? f.a.show || "" : ""
            readonly property real part: f.big / 560
            visible: id !== "" && opacity > 0 && !f.narrow
            show: id; u: f.a && f.a.u !== undefined ? f.a.u : 1; m: f.a && f.a.m || 1; small: false
            width: 640; height: f.big - 48; x: f.wide - 670; y: f.bar + (f.tall - f.bar) / 2 - height / 2 + (id === "heat" ? 26 : id === "memory" ? 30 : 8) * part
            size: part * (id === "heat" ? 0.82 : id === "graphics" ? 0.84 : id === "memory" ? 0.92 : 0.95); opacity: f.soft((f.near - 0.3) / 0.15)
            clip: true
        }
        Picture {
            readonly property string id: f.a ? f.a.show || "" : ""
            visible: id !== "" && opacity > 0
            show: id; u: f.a && f.a.u !== undefined ? f.a.u : 1; m: f.a && f.a.m || 1; small: true; size: 0.215
            width: 150; height: 160; x: f.wide - 225; y: f.mid - 80; opacity: f.soft((0.3 - f.near) / 0.25)
        }
        Row {      // one small hexagon for each large alarm
            visible: f.count > 1 && f.near > 0.5; anchors.horizontalCenter: parent.horizontalCenter; y: f.tall - 40; spacing: 12
            Repeater { model: f.count; Hex { required property int index; r: 10; full: index === f.at; color: Look.alert } }
        }
    }
}
