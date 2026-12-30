import QtQuick
import qs.kit
// A key cap and what it does.
Item {
    id: k
    property string press: ""
    property string word: ""
    property bool off: false              // it does not work yet
    property real cap: 118                // width of the cap; 0: as wide as its text
    property real tall: 34
    signal clicked()
    width: box.width + 20 + name.width; height: tall
    Rectangle { id: box; width: k.cap || label.width + 24; height: k.tall; color: k.off ? "transparent" : Look.line; border { width: k.off ? 1.5 : 0; color: Look.line } Mono { id: label; anchors.centerIn: parent; size: 19; font.weight: Font.DemiBold; text: k.press; color: k.off ? Look.line : Look.bg } }
    Word { id: name; x: box.width + 20; anchors.verticalCenter: parent.verticalCenter; size: 27; font.weight: Font.Medium; text: k.word; color: Look.ink }
    MouseArea { anchors.fill: parent; onClicked: k.clicked() }
}
