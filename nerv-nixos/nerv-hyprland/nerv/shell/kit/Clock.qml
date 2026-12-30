import QtQuick
import Quickshell
import qs.kit
import "Geo.js" as Geo
// Title serif or status cells, chosen live with nerv-ctl. Its right end is at x = 0, its line at y = 0.
Item {
    id: k
    property color color: Look.num
    property bool seconds: false
    property bool exact: false      // small digits below the cells
    readonly property string digits: Qt.formatDateTime(now.date, k.seconds ? "HH:mm:ss" : "HH:mm")
    SystemClock { id: now; precision: k.seconds ? SystemClock.Seconds : SystemClock.Minutes }
    Word { visible: Look.clock === "serif"; x: -width; base: 0; size: 60; font.family: Look.serif; font.weight: Font.Black; text: k.digits; color: k.color }
    Item {
        visible: Look.clock === "cells"
        Repeater {
            model: 24     // 12 cells for hours, then 12 for steps of five minutes
            Poly {
                required property int index
                readonly property bool mins: index >= 12
                readonly property int last: mins ? Math.floor(now.minutes / 5) : now.hours % 12 || 12
                readonly property bool lit: index % 12 < last
                x: -(11.6 - index % 12) * 24 + (mins ? 12 : 0) - 6; y: -46 + (mins ? 21 : 0)
                points: Geo.hex(0, 0, lit ? 12 : 11.5); line: 1
                fill: lit ? Qt.alpha(k.color, 0.95) : "transparent"; stroke: lit ? "transparent" : Qt.alpha(Look.line, 0.45)
            }
        }
        Mono { visible: k.exact; x: -300 - width; base: -14; text: k.digits; color: k.color }
    }
}
