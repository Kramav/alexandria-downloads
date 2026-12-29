import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// The three MAGI blocks. Each entry of "blocks" says what one block shows:
//   cells, level (the grid of hexagons on the wall, see Block.qml)
//   text, kanji (serif letters), sub (small second line), fill (a color, or nothing for an empty block), edge, ink, pulse
//   lines (up to three small lines in place of text), dim (weaker letters), and for the vote on a password:
//   rise (0 to 1, how far the fill has come up), under (the text before it), fade (0 to 1, strength of the text)
Item {
    id: m
    width: 870; height: 640
    property var blocks: [({}), ({}), ({})]
    property bool live: Look.motion
    property bool asleep: false           // nobody can see the wall
    property int pause: 66                // time between two pictures of moving cells
    property real glow: 1                 // brightness of the blocks with "pulse"
    property var dims: [1, 1, 1]          // brightness of each block
    property real far: 1                  // brightness of the lines between them
    property string title: "MAGI"
    property color tint: Look.line        // color of the title
    property var link: [0, 0, 0]          // how far a green line has run: MELCHIOR to BALTHASAR, to CASPER, to MELCHIOR; below 0: from the other end
    Shape {
        preferredRendererType: Shape.CurveRenderer; opacity: m.far
        ShapePath {
            strokeColor: Look.line; strokeWidth: 4; fillColor: "transparent"
            PathMultiline { paths: [[285, 222, 195, 362], [585, 222, 675, 362], [345, 562, 525, 562]].map(p => Geo.pts(p)) }
        }
    }
    Repeater {
        model: [[675, 362, 585, 222], [285, 222, 195, 362], [345, 562, 525, 562]]
        Shape {
            required property int index
            required property var modelData
            readonly property real k: Math.abs(m.link[index] || 0)
            readonly property var way: m.link[index] < 0 ? [modelData[2], modelData[3], modelData[0], modelData[1]] : modelData
            visible: k > 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Look.ok; strokeWidth: 7; fillColor: "transparent"
                startX: way[0]; startY: way[1]
                PathLine { x: way[0] + (way[2] - way[0]) * k; y: way[1] + (way[3] - way[1]) * k }
            }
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
            opacity: m.dims[index]
            Behavior on opacity { enabled: m.live; NumberAnimation { duration: 300 } }
            readonly property var d: m.blocks[index] || ({})
            readonly property var pts: Geo.pts(modelData.p)
            readonly property bool rising: d.rise !== undefined
            readonly property color ink: d.fill && !rising ? Look.bg : d.ink || Look.ink
            readonly property real upper: modelData.p[1]
            readonly property real deep: index === 0 ? 260 : 270
            // On the wall, a block is a grid of cells ("cells": the entries for Block.qml). It then draws itself.
            Loader {
                active: !!b.d.cells
                sourceComponent: Block { n: b.index; name: b.modelData.name; word: b.d.text; level: b.d.level; kind: b.d.cells.kind; much: b.d.cells.much; yellow: b.d.cells.yellow; red: b.d.cells.red; still: !m.live; asleep: m.asleep; pause: m.pause }
            }
            Poly { visible: !b.d.cells; points: b.pts; fill: Look.bg }
            Poly {
                id: body
                visible: !b.d.cells
                points: b.pts
                fill: !b.rising && b.d.fill || Qt.alpha(b.d.ink || Look.line, 0.1)
                Behavior on fill { enabled: m.live; ColorAnimation { duration: 350 } }
                opacity: b.d.pulse ? m.glow : 1
            }
            Word { visible: !b.d.cells; size: 34; font.letterSpacing: 2; color: b.ink; text: b.modelData.name; mid: b.modelData.x; base: b.modelData.y - 28 }
            Word {
                visible: !b.d.cells
                color: b.ink; text: (b.rising ? b.d.under : b.d.text) || ""; mid: b.modelData.x; base: b.modelData.y + 34
                size: b.d.kanji ? 56 : 50; font.family: b.d.kanji ? Look.serif : Look.narrow; font.weight: b.d.kanji ? Font.Black : Font.Bold
            }
            Word { size: 27; color: b.ink; text: b.d.sub || ""; mid: b.modelData.x; base: b.modelData.y + 72 }
            Repeater {
                model: b.d.lines ? b.d.lines.length : 0
                Word {
                    required property int index
                    size: 29; font.letterSpacing: 1; color: b.ink; opacity: b.d.dim ? 0.75 : index === b.d.lines.length - 1 ? 1 : 0.7
                    text: b.d.lines[index] || ""; mid: b.modelData.x; base: b.modelData.y + 14 + index * 34
                }
            }
            // The answer rises like water, and the letters turn dark where it covers them.
            Item {
                visible: b.rising && b.d.rise > 0; clip: true
                y: b.upper + b.deep * (1 - (b.d.rise || 0)); width: m.width; height: b.deep * (b.d.rise || 0)
                Item {
                    y: -parent.y
                    Poly { points: b.pts; fill: b.d.fill || "transparent" }
                    Word { size: 34; font.letterSpacing: 2; color: Look.bg; text: b.modelData.name; mid: b.modelData.x; base: b.modelData.y - 28 }
                    Word { size: 56; font.family: Look.serif; font.weight: Font.Black; color: Look.bg; opacity: b.d.fade === undefined ? 1 : b.d.fade; text: b.d.text || ""; mid: b.modelData.x; base: b.modelData.y + 34 }
                }
            }
            Poly { visible: !b.d.cells; points: b.pts; stroke: b.d.edge || Look.line; line: 5 }
        }
    }
    Title { text: m.title; size: 60; mid: 435; base: 372; color: m.tint }
}
