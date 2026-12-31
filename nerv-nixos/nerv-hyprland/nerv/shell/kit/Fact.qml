import QtQuick
import qs.kit
// One row of a list of facts: a name, and its value at the right.
Item {
    property string name: ""
    property string value: ""
    property color tint: Look.num
    width: parent ? parent.width : 0; height: 38
    Word { id: v; x: parent.width - width; base: 26; width: Math.min(implicitWidth, parent.width * 0.72); elide: Text.ElideRight; size: 24; text: parent.value; color: parent.tint }
    Word { base: 26; width: parent.width - v.width - 12; elide: Text.ElideRight; size: 24; font.weight: Font.Medium; text: parent.name; color: Look.ink }
    Rule { y: 36; width: parent.width; opacity: 0.35 }
}
