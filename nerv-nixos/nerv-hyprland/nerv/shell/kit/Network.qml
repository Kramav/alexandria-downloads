import QtQuick
import qs.kit
// The last 18 readings of the network, the newest on top. They grow out of the right edge.
Item {
    id: n
    property var data18: []
    property bool lost: false
    property bool hollow: false
    Repeater {
        model: 18
        Rectangle {
            required property int index
            readonly property real v: n.lost || n.hollow ? 0 : n.data18[n.data18.length - 1 - index] || 0
            x: -width; y: index * 8; width: 3 + v * 150; height: 5; color: Look.info; opacity: 0.35 + 0.6 * v
        }
    }
}
