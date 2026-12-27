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
    function refresh() { if (!covered) { s = Sense.s; net = Sense.net } }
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
                        y: 352 + index * 40
                        Poly { points: Geo.pts([0, 0, 290, 0, 290, 24, 0, 24]); stroke: Qt.alpha(d.high ? Look.warn : Look.line, 0.6) }
                        Poly { points: Geo.pts([0, 0, 290 * d.use, 0, 290 * d.use, 24, 0, 24]); fill: d.high ? "transparent" : Look.line; stripe: d.high ? Look.warn : "transparent" }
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
            Item {      // pulse: beats faster when the system load rises
                x: 60; y: w.tall ? 1760 : 960; width: w.tall ? 960 : 1800; height: 1
                Word { text: "SYSTEM LOAD"; size: 22; opacity: 0.7; font.letterSpacing: 2; x: parent.width / 2 - width / 2; y: -112 }
                Item {
                    y: -75; width: parent.width; height: 150; clip: true
                    Shape {
                        id: line
                        y: 75; preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: Look.ok; strokeWidth: 3; fillColor: "transparent"
                            PathPolyline {
                                path: { const o = []; for (let x = 0; x <= 2160; x += 6) { const q = (x / 300) % 1; o.push(Qt.point(x, -(q > 0.45 && q < 0.55 ? 70 * Math.sin((q - 0.45) * 62.8) : 4 * Math.sin(x * Math.PI / 50)))) } return o }
                            }
                        }
                        // About 30 steps a second is enough here, and it costs far less than the full screen rate.
                        Timer { interval: 33; repeat: true; running: w.move; onTriggered: line.x = (line.x - 3.1 * (1 + 2 * Math.min(1.5, w.s.load))) % 300 }
                    }
                }
            }
        }
        Item {
            x: w.full ? (w.tall ? 660 : 1560) : page.width / 2 - 145; y: w.full ? (w.tall ? 1380 : 642) : page.height / 2 - 90
            Word { text: "TOKYO-3"; size: 52; color: Look.ink; font.family: Look.serif; font.weight: Font.Black; y: -14 }
            Clock { y: 76; width: 290; height: Look.clock === "cells" ? 118 : 66; seconds: w.move }
        }
    }
    Crt { anchors.fill: parent; opacity: w.covered ? 0.5 : 1 }
}
