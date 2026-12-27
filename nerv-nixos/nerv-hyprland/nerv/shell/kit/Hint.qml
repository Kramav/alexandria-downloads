import QtQuick
import qs.kit
import "Geo.js" as Geo
// A small box, out of the way, that names the keys you can press: [["ESC", "Go back"], ...]
Item {
    id: k
    property var keys: []
    property bool red: false
    width: row.width + 32; height: 44
    Poly { points: Geo.cut(0, 0, k.width, k.height, 7); fill: Look.bg; stroke: k.red ? Look.alert : Look.line; line: k.red ? 2 : 1 }
    Row {
        id: row
        x: 16; spacing: 26; anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: k.keys
            Row {
                required property var modelData
                spacing: 10
                Item {
                    visible: modelData[0] !== ""
                    width: name.width + 20; height: 28
                    Poly { points: Geo.cut(0, 0, parent.width, 28, 5); fill: Look.line }
                    Word { id: name; text: modelData[0]; size: 20; font.weight: Font.Bold; color: Look.bg; anchors.centerIn: parent }
                }
                Word { text: modelData[1]; size: 22; color: Look.ink; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
}
