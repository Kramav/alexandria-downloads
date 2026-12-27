import QtQuick
import qs.kit
Item {
    id: k
    property string label
    property var modes: []
    property int cols: 4
    property real r: modes.length > 16 ? 26 : 34
    readonly property int perRow: modes.length > 16 ? 6 : cols
    Word { text: k.label; size: 27; font.letterSpacing: 2; y: -46 }
    Repeater {
        model: k.modes.length
        Cell {
            required property int index
            readonly property int row: Math.floor(index / k.perRow)
            r: k.r; mode: k.modes[index] || "idle"
            x: (index % k.perRow) * k.r * 1.82 + (row % 2) * k.r * 0.91
            y: row * k.r * 1.6
        }
    }
}
