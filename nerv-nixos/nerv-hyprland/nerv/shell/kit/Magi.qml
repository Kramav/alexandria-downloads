import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// The three MAGI blocks. Each entry of "blocks" says what one block shows:
//   text, kanji (serif letters), sub (small second line), fill (a color, or nothing for an empty block), edge, ink, pulse
Item {
    id: m
    width: 870; height: 640
    property var blocks: [({}), ({}), ({})]
    property bool quiet: false            // shapes only, no words
    property bool live: Look.motion
    property real glow: 1                 // brightness of the blocks with "pulse"
    // The mode of a password screen as three blocks. All three show the one real answer.
    function verdict(mode, beat) {
        return [0, 1, 2].map(i => mode === "yes" ? { text: "承認", kanji: true, fill: Look.area }
            : mode === "no" ? { text: "否決", kanji: true, fill: Look.alert, edge: Look.alert }
            : mode === "think" ? { text: "審議中", kanji: true, fill: Look.motion && (beat + i * 2) % 5 >= 2 ? undefined : Look.num, ink: Look.num }
            : { text: "OFFLINE", ink: Look.line });
    }
    Shape {
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Look.line; strokeWidth: 4; fillColor: "transparent"
            PathMultiline { paths: [[285, 222, 195, 362], [585, 222, 675, 362], [345, 562, 525, 562]].map(p => Geo.pts(p)) }
        }
    }
    Repeater {
        model: [
            { name: "BALTHASAR · 2", x: 435, y: 117, p: [245, 2, 625, 2, 625, 182, 545, 262, 325, 262, 245, 182] },
            { name: "CASPER · 3", x: 160, y: 522, p: [5, 362, 245, 362, 345, 462, 345, 632, 5, 632] },
            { name: "MELCHIOR · 1", x: 710, y: 522, p: [865, 362, 625, 362, 525, 462, 525, 632, 865, 632] }
        ]
        Item {
            id: b
            required property int index
            required property var modelData
            readonly property var d: m.blocks[index] || ({})
            readonly property var pts: Geo.pts(modelData.p)
            readonly property color ink: d.fill ? Look.bg : d.ink || Look.ink
            Poly { points: b.pts; fill: Look.bg }
            Poly {
                id: body
                points: b.pts
                fill: b.d.fill || Qt.alpha(b.d.ink || Look.line, 0.1)
                Behavior on fill { enabled: m.live; ColorAnimation { duration: 350 } }
                opacity: b.d.pulse ? m.glow : 1
            }
            Poly { points: b.pts; stroke: b.d.edge || Look.line; line: 5 }
            Word { visible: !m.quiet; size: 34; font.letterSpacing: 2; color: b.ink; text: b.modelData.name; mid: b.modelData.x; base: b.modelData.y - 28 }
            Word {
                visible: !m.quiet; color: b.ink; text: b.d.text || ""; mid: b.modelData.x; base: b.modelData.y + 34
                size: b.d.kanji ? 56 : 50; font.family: b.d.kanji ? Look.serif : Look.narrow; font.weight: b.d.kanji ? Font.Black : Font.Bold
            }
            Word { visible: !m.quiet; size: 27; color: b.ink; text: b.d.sub || ""; mid: b.modelData.x; base: b.modelData.y + 72 }
        }
    }
    Title { visible: !m.quiet; text: "MAGI"; size: 60; mid: 435; base: 372 }
}
