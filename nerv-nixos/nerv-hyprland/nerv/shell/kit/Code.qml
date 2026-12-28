import QtQuick
import qs.kit
// The code block: one large number and four lines below it. Every value is real; the guide explains each number.
Item {
    id: c
    property string number: ""
    property var rows: []                 // [["FILE", "FIREFOX"], ...]
    property color tint: Look.line
    property real wide: 460               // a longer line is cut
    property bool type: Look.motion       // letters appear one after the other
    property real q: 1
    onNumberChanged: if (type) typing.restart()
    Component.onCompleted: if (type && number !== "") typing.restart()
    NumberAnimation { id: typing; target: c; property: "q"; from: 0; to: 1; duration: 700; onStopped: c.q = 1 }
    function part(s, k) { return s.slice(0, Math.ceil(Math.max(0, Math.min(1, k)) * s.length)) }
    Word { text: "CODE: " + c.part(c.number, c.q * 2); size: 66; font.weight: Font.Bold; font.letterSpacing: 2; color: c.tint; base: 50 }
    Repeater {
        model: c.rows.length
        Word {
            required property int index
            readonly property var row: c.rows[index] || ["", ""]
            x: 52; base: 98 + index * 34; size: 26; font.letterSpacing: 4; color: c.tint
            width: c.wide; elide: Text.ElideRight
            text: c.part(row[0] + " : " + String(row[1]).toUpperCase(), c.q * 3 - index * 0.5)
        }
    }
}
