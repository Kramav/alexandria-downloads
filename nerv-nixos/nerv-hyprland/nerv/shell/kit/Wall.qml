import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// The desktop wall. Every shape is a real reading from Sense.
Item {
    id: w
    property bool covered: false          // windows are on top: dim, and stop moving
    property bool full: true              // false on second monitors: net, clock and nothing else
    readonly property bool move: Look.motion && !covered && !Sense.onBattery
    readonly property bool tall: height > width
    // Behind windows the wall keeps its last readings, so nothing is drawn again.
    property var s: Sense.s
    property var net: Sense.net
    property var keys: Sense.keys
    function refresh() { if (!covered) { s = Sense.s; net = Sense.net; keys = Sense.keys } }
    onCoveredChanged: refresh()
    Connections { target: Sense; function onNetChanged() { w.refresh() } }
    Backdrop { anchors.fill: parent }
    Item {
        id: page
        width: w.tall ? 1080 : 1920; height: w.tall ? 1920 : 1080
        anchors.centerIn: parent
        scale: Math.min(w.width / width, w.height / height)
        opacity: w.covered ? 0.3 : 1
        Behavior on opacity { enabled: Look.motion; NumberAnimation { duration: 400 } }

        Item {
            visible: w.full
            Magi { x: w.tall ? 105 : 525; y: w.tall ? 150 : 208; live: w.move; use: [w.s.mem, w.s.gpu, w.s.cpu]; gpuLabel: w.s.gpuLabel }
            Item {      // left column
                x: w.tall ? 120 : 70; y: w.tall ? 900 : 156
                Cluster { label: "CORES"; modes: w.s.threads }
                Cluster { y: 330; label: "SERVICES"; modes: w.s.services }
                Word { x: 140; y: 288; width: 290; elide: Text.ElideRight; size: 22; color: Look.bad; text: w.s.failed.join("  ").toUpperCase() }
                Cluster { y: 560; label: "SHIELD"; modes: w.s.shield }
                Repeater {
                    model: ["FIRE\nWALL", "UP\nDATE", "TOR"]
                    Word { required property int index; required property string modelData; text: modelData; size: 20; opacity: 0.8; lineHeight: 0.9; horizontalAlignment: Text.AlignHCenter; x: 30 + index * 62 - width / 2; y: 634 }
                }
            }
            Item {      // right column
                x: w.tall ? 660 : 1560; y: 0
                transform: Translate { y: w.tall ? 744 : 0 }
                Word { y: 110; text: "NETWORK"; size: 27; font.letterSpacing: 2 }
                Repeater {
                    model: 14
                    Rectangle {
                        required property int index
                        color: Look.info; opacity: 0.85; width: 13; x: index * 21
                        height: 4 + 90 * w.net[index]; y: 246 - height
                    }
                }
                Word { y: 300; text: "DISKS"; size: 27; font.letterSpacing: 2 }
                Repeater {
                    model: w.s.disks.length
                    Item {
                        id: d
                        required property int index
                        readonly property real use: w.s.disks[index] ? w.s.disks[index].use : 0
                        readonly property bool high: use > 0.9
                        y: 342 + index * 46
                        Word { size: 18; opacity: 0.8; width: 290; elide: Text.ElideLeft; text: w.s.disks[d.index] ? w.s.disks[d.index].name : "" }
                        Poly { points: Geo.pts([0, 23, 290, 23, 290, 39, 0, 39]); stroke: Qt.alpha(d.high ? Look.warn : Look.line, 0.6) }
                        Poly { points: Geo.pts([0, 23, 290 * d.use, 23, 290 * d.use, 39, 0, 39]); fill: d.high ? "transparent" : Look.line; stripe: d.high ? Look.warn : "transparent" }
                    }
                }
                Item {
                    visible: w.s.heat !== null
                    Word { y: 490; text: "HEAT"; size: 27; font.letterSpacing: 2 }
                    Repeater {
                        model: 12       // 30 to 100 degrees
                        Rectangle {
                            required property int index
                            readonly property bool on: w.s.heat !== null && w.s.heat >= 30 + index * 5.8
                            x: index * 24.6; y: 538; width: 18; height: 46
                            color: !on ? Look.line : index > 9 ? Look.bad : index > 7 ? Look.warn : Look.ok
                            opacity: on ? 0.9 : 0.15
                        }
                    }
                }
            }
            Item {      // key presses: one bar for each reading, newest on the right
                id: strip
                visible: w.keys.length > 0
                x: w.tall ? 120 : 70; y: w.tall ? 1760 : 975; width: w.tall ? 840 : 1780
                readonly property real pitch: width / Math.max(1, w.keys.length)
                Word { text: "10 MIN AGO"; size: 22; opacity: 0.7; font.letterSpacing: 2; y: -100 }
                Word { text: "KEY PRESSES"; size: 27; font.letterSpacing: 2; x: (parent.width - width) / 2; y: -104 }
                Word { text: "NOW"; size: 22; opacity: 0.7; font.letterSpacing: 2; x: parent.width - width; y: -100 }
                Shape {
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: Look.ok; strokeWidth: strip.pitch * 0.65; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                        // Ten presses a second is full height. The square root keeps single presses visible.
                        PathMultiline {
                            paths: w.keys.map((k, i) => { const x = (i + 0.5) * strip.pitch, h = 1.5 + 68 * Math.sqrt(Math.min(1, k / 10)); return Geo.pts([x, -h, x, h]) })
                        }
                    }
                }
            }
        }
        Item {
            x: w.full ? (w.tall ? 660 : 1560) : page.width / 2 - 145; y: w.full ? (w.tall ? 1380 : 642) : page.height / 2 - 90
            Word { text: w.s.host.toUpperCase(); size: 52; color: Look.ink; font.family: Look.serif; font.weight: Font.Black; y: -14; width: 290; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20; elide: Text.ElideRight; height: 76; verticalAlignment: Text.AlignBottom }
            Clock { y: 76; width: 290; height: Look.clock === "cells" ? 118 : 66; seconds: w.move }
        }
    }
    Crt { anchors.fill: parent; opacity: w.covered ? 0.5 : 1 }
}
