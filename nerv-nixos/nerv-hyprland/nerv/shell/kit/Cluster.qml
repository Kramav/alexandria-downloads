import QtQuick
import qs.kit
// Rows of status cells, side by side. "small" lets a big processor fit in the same place.
Item {
    id: k
    property var modes: []
    property bool small: false
    property color fault: Look.bad
    property color work: Look.line
    property bool loud: false
    property real glow: 1           // brightness of a fault
    readonly property bool many: small && modes.length > 16
    readonly property real r: many ? 13.5 : 20
    readonly property int perRow: many ? 12 : 8
    Repeater {
        model: k.modes.length
        Cell {
            required property int index
            readonly property int row: Math.floor(index / k.perRow)
            r: k.r; mode: k.modes[index] || "idle"; fault: k.fault; work: k.work; loud: k.loud; opacity: mode === "bad" ? k.glow : 1
            x: (index % k.perRow) * k.r * 1.9 + (row % 2) * k.r * 0.95
            y: row * k.r * 1.65
        }
    }
}
