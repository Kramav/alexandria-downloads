import QtQuick
import qs.kit
// One row that you can choose: a number, a name, what it means, and its command at the right.
Item {
    id: p
    property string mark: ""
    property string name: ""
    property string more: ""
    property string code: ""
    property string tail: ""
    property bool on: false
    property bool faint: false
    property color tint: Look.line
    signal clicked()
    width: parent ? parent.width : 0; height: 78
    Rectangle { visible: p.on; width: parent.width; height: parent.height - 8; color: Qt.alpha(p.tint, 0.1); Rectangle { width: 4; height: parent.height; color: p.tint } }
    Mono { x: 22; base: 44; size: 20; text: p.mark; color: Look.num }
    Word { x: p.mark ? 62 : 22; base: 34; width: r.x - x - 20; elide: Text.ElideRight; size: 28; text: p.name; color: p.faint ? Look.line : p.on ? p.tint === Look.line ? Look.num : p.tint : Look.ink }
    Word { x: p.mark ? 62 : 22; base: 61; width: r.x - x - 20; elide: Text.ElideRight; size: 21; font.weight: Font.Medium; text: p.more; opacity: 0.8 }
    Column {
        id: r
        x: parent.width - width - 16; y: p.tail && p.code ? 8 : 20; spacing: 2
        Mono { anchors.right: parent.right; size: 18; text: p.code; opacity: p.faint ? 0.6 : 1 }
        Word { anchors.right: parent.right; visible: p.tail !== ""; size: 21; font.weight: Font.Medium; text: p.tail; opacity: 0.8 }
    }
    Rule { y: parent.height - 4; width: parent.width; opacity: 0.35 }
    MouseArea { anchors.fill: parent; onClicked: p.clicked() }
}
