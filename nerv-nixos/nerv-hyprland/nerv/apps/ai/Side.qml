import QtQuick
import qs.kit
// Only values that the provider or the helper reports. What nobody reports is not shown.
Item {
    id: f
    property var ai
    property var app
    property bool empty: false
    readonly property var d: ai.facts
    readonly property real part: d.limit ? Math.min(1, d.memory / d.limit) : 0
    readonly property var files: Object.entries(d.files || {}).reverse()
    function thousand(n) { return n >= 1e6 ? (n / 1e6).toFixed(2) + " M" : n >= 1000 ? (n / 1000).toFixed(1) + " K" : String(n || 0) }
    property real now: 0
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: f.ai.since > 0 && f.app.seen; onTriggered: f.now = Date.now() / 1000 }
    readonly property real time: ai.seconds + (ai.since > 0 ? Math.max(0, now - ai.since) : 0)

    Word { base: 48; size: 26; font.letterSpacing: 3; width: parent.width; elide: Text.ElideRight; text: f.ai.partner.toUpperCase() }
    Word { base: 80; size: 25; font.weight: Font.Medium; width: parent.width; elide: Text.ElideRight; text: f.d.model || f.ai.model; color: Look.ink }
    Mono { base: 134; size: 20; text: "MEMORY OF THIS TALK" }
    Word { x: parent.width - width; base: 135; size: 31; text: f.d.limit ? Math.round(f.part * 100) + "%" : f.d.memory ? f.thousand(f.d.memory) : ""; color: f.part > 0.85 ? Look.alert : f.part > 0.7 ? Look.warn : Look.num }
    Canvas {
        id: cells
        y: 150; width: parent.width; height: 176
        property int full: Math.ceil(f.part * 280)
        property color c: f.part > 0.85 ? Look.alert : f.part > 0.7 ? Look.warn : Look.line
        visible: f.d.limit > 0
        onFullChanged: requestPaint(); onCChanged: requestPaint(); onWidthChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"), s = (width - 8) / 28.5; g.reset(); g.lineWidth = 1;
            for (let i = 0; i < 280; i++) {
                const r = Math.floor(i / 28), x = s / 2 + (i % 28) * s + (r % 2) * s / 2, y = 10 + r * s * 0.87, a = s * 0.46;
                g.beginPath(); for (let j = 0; j < 6; j++) { const u = Math.PI / 3 * j + Math.PI / 6; g.lineTo(x + a * Math.cos(u), y + a * Math.sin(u)) } g.closePath();
                g.globalAlpha = i < full ? i === full - 1 ? 1 : 0.6 + 0.4 * ((i * 7) % 5) / 5 : 0.35;
                if (i < full) { g.fillStyle = c; g.fill() } else { g.strokeStyle = Look.line; g.stroke() }
            }
        }
    }
    Word { visible: !f.d.limit; y: 156; width: parent.width; wrapMode: Text.Wrap; size: 24; font.weight: Font.Medium; text: f.empty ? "" : "The provider does not say how large its memory is."; color: Look.line }

    component Line: Item { id: l; property string name; property string value; property color c: Look.num; width: f.width; height: 34; Word { base: 25; size: 25; font.weight: Font.Medium; width: parent.width - v2.width - 14; elide: Text.ElideMiddle; text: l.name; color: Look.ink } Word { id: v2; x: parent.width - width; base: 25; size: 24; text: l.value; color: l.c } Rule { y: 33; width: parent.width; opacity: 0.25 } }
    Column {
        y: 356; width: parent.width; spacing: 30
        Column {
            width: parent.width; visible: f.files.length > 0
            Mono { size: 20; text: "FILES IT TOUCHED"; bottomPadding: 6 }
            Repeater { model: f.files.slice(0, 5); Line { required property var modelData; name: modelData[0]; value: modelData[1]; c: modelData[1] === "changed" ? Look.warn : Look.info } }
            Mono { visible: f.files.length > 5; size: 18; topPadding: 6; text: "AND " + (f.files.length - 5) + " MORE" }
        }
        Column {
            width: parent.width; visible: !f.empty
            Mono { size: 20; text: "THIS TALK"; bottomPadding: 6 }
            Line { name: "Time"; value: Math.floor(f.time / 60) + ":" + String(Math.floor(f.time % 60)).padStart(2, "0") }
            Line { name: "Lines"; value: "+" + (f.d.more || 0) + "  -" + (f.d.less || 0) }
            Line { name: "Commands"; value: String(f.d.commands || 0) }
            Line { name: "Tokens sent, received"; value: f.thousand(f.d.sent) + "   " + f.thousand(f.d.got) }
            Line { name: f.d.estimate ? "Estimate, not your bill" : "Cost, as reported"; value: "$" + (f.d.cost || 0).toFixed(2); visible: typeof f.d.cost === "number" }
        }
        Column {
            width: parent.width; visible: f.ai.talks.length > 1
            Mono { size: 20; text: "OTHER TALKS"; bottomPadding: 6 }
            Repeater {
                model: f.ai.talks.filter(t => t.id !== f.ai.talk).slice(0, 5)
                Line { required property var modelData; required property int index; name: (index + 1) + "   " + modelData.title; value: ({ asks: "waits for you", works: "works", idle: "" })[modelData.state]; c: modelData.state === "asks" ? Look.alert : Look.ok; MouseArea { anchors.fill: parent; onClicked: f.ai.other(parent.index) } }
            }
        }
    }
    Hints { y: f.height - height - 14; most: f.width; ai: f.ai; app: f.app; empty: f.empty }
}
