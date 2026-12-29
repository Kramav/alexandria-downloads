import QtQuick
import qs.kit
import "Geo.js" as Geo
// One slim row at the bottom of the screen: a minimized alarm (red) or a warning (yellow). 1920 x 56, or wider.
Item {
    id: n
    property var a: null
    property bool alarm: false
    property string act: ""               // the advice, when Super+A does it
    property bool hides: false            // Super+I takes this row away
    property int more: 0                  // so many older warnings have no row
    signal clicked()
    readonly property color tint: alarm ? Look.alert : a && a.limit ? Look.bad : Look.warn
    height: 56
    Rectangle { anchors.fill: parent; color: n.tint }
    Poly { points: Geo.pts([24, 0, 120, 0, 120, 56, 24, 56]); stripe: Look.bg; step: 40 }
    Rectangle { width: 24; height: 56; color: Look.bg }
    Title { x: 140; base: 42; size: 38; color: Look.bg; text: Look.tr(n.alarm ? "警報" : n.a && n.a.limit ? "限界" : "注意") }
    Word { x: 250; base: 41; size: 38; width: Math.max(100, right.x - 280); elide: Text.ElideRight; font.letterSpacing: 2; font.weight: Font.Bold; color: Look.bg; text: n.a ? n.a.text || "" : "" }
    Row {
        id: right
        x: n.width - 40 - width; spacing: 26; height: 56
        Repeater {
            model: [["", n.more ? `AND ${n.more} MORE` : ""], [n.act !== "" ? "SUPER+A" : "", n.act !== "" ? n.act : n.a ? n.a.advice && !n.a.act ? n.a.advice : "" : ""], [n.hides ? "SUPER+I" : "", n.hides ? "HIDE" : ""]].filter(k => k[1] !== "")
            Row {
                required property var modelData
                spacing: 10; anchors.verticalCenter: parent.verticalCenter
                Rectangle { visible: modelData[0] !== ""; width: cap.width + 20; height: 34; color: Look.bg; Word { id: cap; text: modelData[0]; size: 23; font.weight: Font.Bold; color: n.tint; anchors.centerIn: parent } }
                Word { text: modelData[1]; size: 28; font.weight: Font.Bold; color: Look.bg; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
    MouseArea { anchors.fill: parent; enabled: n.alarm; onClicked: n.clicked() }
}
