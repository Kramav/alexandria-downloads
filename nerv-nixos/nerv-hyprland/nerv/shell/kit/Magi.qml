import QtQuick
import qs.kit
import "Cells.js" as Cells
// The three MAGI blocks. (0, 0) of this item is their middle. Each entry of "blocks" says what one block shows:
//   u, act, hot, kind, much, lift, rise, hollow, base, strong, flood, wash, rim, edge: see Block.qml
//   word (serif letters), tint (their color), num (the reading), lines (up to three lines of a debate), talk (0 to 1: they take the place of the word)
// "links": lines that run between two blocks: [from, to, how far 0 to 1, strength 0 to 1, color, dot]
Item {
    id: m
    property var blocks: [({}), ({}), ({})]
    property var links: []
    property real k: 0.98
    property bool live: Look.motion
    property bool asleep: false
    property int pause: 200
    property string title: "MAGI"
    property color tint: Look.line
    component Beam: Rectangle {
        property real ax; property real ay; property real bx; property real by
        x: ax * m.k; y: ay * m.k - height / 2; width: Math.hypot(bx - ax, by - ay) * m.k; height: 1.2
        transformOrigin: Item.Left; rotation: Math.atan2(by - ay, bx - ax) * 180 / Math.PI; antialiasing: true
    }
    Repeater { model: Cells.LINKS; Beam { required property var modelData; ax: modelData[2]; ay: modelData[3]; bx: modelData[4]; by: modelData[5]; color: Look.line; opacity: 0.55 } }
    Repeater {
        model: m.links.length
        Item {
            id: l
            required property int index
            readonly property var d: m.links[index] || [0, 1, 0, 0, "transparent", false]
            readonly property var way: Cells.LINKS.find(q => q[0] === Math.min(d[0], d[1]) && q[1] === Math.max(d[0], d[1])) || Cells.LINKS[0]
            readonly property var ends: d[0] < d[1] ? way.slice(2) : [way[4], way[5], way[2], way[3]]
            readonly property real tx: ends[0] + (ends[2] - ends[0]) * d[2]
            readonly property real ty: ends[1] + (ends[3] - ends[1]) * d[2]
            visible: d[2] > 0 && d[3] > 0; opacity: d[3]
            Beam { ax: l.ends[0]; ay: l.ends[1]; bx: l.tx; by: l.ty; height: 2.6; color: l.d[4] }
            Poly { visible: !!l.d[5]; points: { const o = []; for (let i = 0; i < 6; i++) o.push(Qt.point(l.tx * m.k + 9 * Math.cos(Math.PI / 3 * i + Math.PI / 6), l.ty * m.k + 9 * Math.sin(Math.PI / 3 * i + Math.PI / 6))); return o } fill: l.d[4] }
        }
    }
    Repeater {
        model: 3
        Item {
            id: b
            required property int index
            readonly property var d: m.blocks[index] || ({})
            readonly property var s: cells.shape
            readonly property real talk: d.lines && d.lines.length ? (d.talk === undefined ? 1 : d.talk) : 0
            readonly property color tint: d.tint || Look.word
            Block {
                id: cells
                n: b.index; k: m.k; still: !m.live; asleep: m.asleep; pause: m.pause
                u: b.d.u || 0; act: b.d.act || 0; hot: b.d.hot || 0; kind: b.d.kind || ""; much: b.d.much || 0; talk: b.talk; lift: b.d.lift || 0; rise: b.d.rise || 0
                hollow: !!b.d.hollow; number: !!b.d.num; base: b.d.base || Look.area; strong: !!b.d.strong; flood: b.d.flood || Look.ok; wash: b.d.wash || 0; rim: b.d.rim || Look.line; edge: b.d.edge || 0
            }
            x: 0; y: 0
            readonly property real mx: s.x + s.mx
            readonly property real my: s.y + s.my
            Word { mid: b.mx; base: b.my - 16; size: 24; font.weight: Font.Medium; font.letterSpacing: 2; text: Cells.SHAPE[b.index].name; color: b.d.head || Look.name }
            Word { mid: b.mx; base: b.my + 36; size: 44; font.family: Look.serif; font.weight: Font.Black; text: b.d.word || ""; color: b.tint; opacity: 0.92 * (1 - b.talk); visible: opacity > 0.02 }
            Word { mid: b.mx; base: b.my + 70; size: b.d.hot > 0.5 || b.d.kind ? 30 : 26; font.weight: b.d.hot > 0.5 || b.d.kind ? Font.DemiBold : Font.Medium; font.letterSpacing: 1; text: b.d.num || ""; color: b.tint; opacity: (1 - b.talk) * 0.95; visible: opacity > 0.02 }
            Repeater {
                model: b.talk > 0.02 ? b.d.lines.slice(-3) : []
                Word {
                    required property int index
                    required property string modelData
                    mid: b.mx; base: b.my + 14 + index * 28; width: Math.min(implicitWidth, 224); fontSizeMode: Text.HorizontalFit; minimumPixelSize: 17
                    size: 26; font.weight: Font.Medium; font.letterSpacing: 1; color: Look.word; text: modelData; opacity: b.talk * (index === Math.min(3, b.d.lines.length) - 1 ? 1 : 0.6)
                }
            }
        }
    }
    Word { mid: 0; base: 30 * m.k; size: 38 * m.k + 2; font.family: Look.serif; font.weight: Font.Black; text: m.title; color: m.tint }
}
