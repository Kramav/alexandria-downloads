import QtQuick
import Quickshell
import qs.kit
import "Geo.js" as Geo
// Title serif or status cells, chosen live with nerv-ctl.
Item {
    id: k
    property color color: Look.num
    property bool seconds: false
    property bool exact: false      // show small digits beside the cells
    readonly property string digits: Qt.formatDateTime(now.date, k.seconds ? "HH:mm:ss" : "HH:mm")
    SystemClock { id: now; precision: k.seconds ? SystemClock.Seconds : SystemClock.Minutes }
    Fit { visible: Look.clock === "serif"; anchors.fill: parent; text: k.digits; color: k.color }
    Item {
        id: cells
        visible: Look.clock === "cells"
        readonly property real r: Math.min(k.width / 11.6, k.height / 6.9)
        Repeater {
            model: 24     // 12 cells for hours, then 12 for steps of five minutes
            Poly {
                required property int index
                readonly property bool mins: index >= 12
                readonly property int i: index % 12
                readonly property int last: mins ? Math.floor(now.minutes / 5) : (now.hours % 12 || 12) - 1
                readonly property color tint: mins ? Look.line : k.color
                points: Geo.hex(cells.r, cells.r, cells.r * 0.93)
                x: (i % 6) * cells.r * 1.82 + (Math.floor(i / 6) % 2) * cells.r * 0.91
                y: Math.floor(i / 6) * cells.r * 1.6 + (mins ? cells.r * 3.7 : 0)
                fill: i <= last ? Qt.alpha(tint, i === last ? 1 : 0.6) : "transparent"
                stroke: Qt.alpha(tint, i <= last ? 0.8 : 0.3)
            }
        }
        Fit { visible: k.exact; x: k.width * 0.74; y: k.height * 0.36; width: k.width * 0.26; height: k.height * 0.26; text: k.digits; color: k.color }
    }
}
