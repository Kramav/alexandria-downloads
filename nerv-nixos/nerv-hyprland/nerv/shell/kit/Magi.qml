import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// The three MAGI blocks. mode "wall" shows load; the other modes show the password vote.
Item {
    id: m
    width: 870; height: 640
    property string mode: "wall"                  // wall, rest, think, yes, no
    property var use: [0, 0, 0]                   // memory, graphics, processor
    property string gpuLabel: "GRAPHICS"
    property bool live: Look.motion             // false: jump to a new level at once
    property int beat: 0
    Timer { interval: 130; repeat: true; running: m.mode === "think" && Look.motion; onTriggered: m.beat++ }
    Shape {
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            // The blocks are see-through, so each bar is cut to end exactly on the block outlines.
            strokeColor: "transparent"; fillColor: Qt.alpha(Look.line, 0.8)
            PathMultiline {
                paths: [[309.3, 246.3, 320.7, 257.7, 237.1, 362, 216.6, 362], [560.7, 246.3, 549.3, 257.7, 632.9, 362, 653.4, 362],
                        [345, 564, 525, 564, 525, 580, 345, 580]].map(p => Geo.close(Geo.pts(p)))
            }
        }
    }
    component Names: Item {
        id: n
        required property var block
        property color color
        width: 870; height: 640
        Word { size: 34; font.letterSpacing: 2; color: n.color; text: n.block.modelData.name; x: n.block.modelData.x - width / 2; y: n.block.modelData.y - 62 }
        Word {
            size: n.block.wall ? 52 : 58; color: n.color; x: n.block.modelData.x - width / 2; y: n.block.modelData.y - (n.block.wall ? 22 : 30)
            font.family: n.block.wall ? Look.narrow : Look.serif; font.weight: n.block.wall ? Font.Bold : Font.Black
            text: n.block.wall ? n.block.modelData.what : n.block.vote === "rest" ? "待機" : n.block.vote === "think" ? "審議中" : n.block.against ? "否決" : "承認"
        }
    }
    Repeater {
        model: [
            { name: "BALTHASAR 2", what: "MEMORY", x: 435, y: 118, p: [245, 2, 625, 2, 625, 182, 545, 262, 325, 262, 245, 182] },
            { name: "CASPER 3", what: m.gpuLabel, x: 172, y: 522, p: [5, 362, 245, 362, 345, 462, 345, 632, 5, 632] },
            { name: "MELCHIOR 1", what: "PROCESSOR", x: 698, y: 522, p: [865, 362, 625, 362, 525, 462, 525, 632, 865, 632] }
        ]
        Item {
            id: b
            required property int index
            required property var modelData
            readonly property real level: m.use[index] || 0
            readonly property var pts: Geo.pts(modelData.p)
            readonly property string vote: m.mode
            readonly property bool wall: vote === "wall"
            readonly property bool against: vote === "no"      // one real answer, so all three agree
            readonly property bool high: wall && level > 0.9
            readonly property bool lit: m.mode === "yes" || m.mode === "no" || (m.mode === "think" && (!Look.motion || (m.beat + index * 2) % 5 < 2))
            readonly property color tint: against ? Look.bad : high ? Look.warn : (m.mode === "rest" || m.mode === "think") ? Look.line : Look.ok
            readonly property color txt: wall ? Look.ink : lit ? Look.bg : tint
            property real shown: level
            readonly property real edge: modelData.p[1]
            readonly property real low: index ? 632 : 262
            readonly property real fillY: low - (low - edge) * Math.min(1, shown)
            Behavior on shown { enabled: m.live; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
            Poly { points: b.pts; fill: Qt.alpha(b.tint, b.lit && !b.wall ? 1 : 0.14); stroke: b.tint; line: 5 }
            Poly {
                visible: b.wall
                points: Geo.below(b.pts, b.fillY)
                fill: b.high ? "transparent" : Qt.alpha(b.tint, 0.75)
                stripe: b.high ? b.tint : "transparent"; step: 34
            }
            Rectangle { visible: b.high; color: Look.bg; opacity: 0.85; width: 250; height: 116; x: b.modelData.x - 125; y: b.modelData.y - 66 }
            Names { block: b; color: b.txt }
            Item {      // the same words in black, only where the fill is behind them
                visible: b.wall && !b.high
                y: b.fillY; width: m.width; height: m.height - y; clip: true
                Names { y: -b.fillY; block: b; color: Look.bg }
            }
        }
    }
    Fit { x: 350; y: 304; width: 170; height: 56; text: "MAGI"; color: Look.line }
}
