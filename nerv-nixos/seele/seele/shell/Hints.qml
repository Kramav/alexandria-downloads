import QtQuick
import qs
// The keys that you can press now: [["ESC", "Hang up"], ...]
Item {
    id: k
    property var keys: []
    width: row.width + 32; height: 44
    visible: keys.length > 0
    Frame { anchors.fill: parent; fill: Look.ground; line: 1; corner: 7 }
    Row {
        id: row
        x: 16; spacing: 26; anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: k.keys
            Row {
                required property var modelData
                spacing: 10
                Item {
                    width: name.width + 20; height: 28
                    Frame { anchors.fill: parent; fill: Look.line; line: 0.01; corner: 5 }
                    Word { id: name; text: modelData[0]; size: 20; font.weight: Font.Bold; color: Look.ground; anchors.centerIn: parent }
                }
                Word { text: modelData[1]; size: 22; color: Look.ink; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
}
