import QtQuick
import qs.kit
// One row at the bottom: a minimized alarm (red) or a warning (yellow). 46 units high. It lies over the window, and the window keeps its size.
Item {
    id: n
    property var a: null
    property bool alarm: false
    property string act: ""               // what Super+A does with this row
    property bool hides: false            // Super+I takes this row away
    property int more: 0                  // so many older warnings have no row
    signal clicked()
    readonly property color tint: alarm ? Look.alert : a && a.limit ? Look.bad : Look.warn
    height: 46
    Rectangle { anchors.fill: parent; color: Look.bg }
    Rectangle { width: 276; height: parent.height; color: n.tint }
    Rectangle { width: parent.width; height: 1.5; color: n.tint }
    Title { x: 20; base: 36; size: 32; color: Look.bg; text: Look.tr(n.alarm ? "警報" : n.a && n.a.limit ? "限界" : "注意") }
    Mono { id: what; x: 300; base: 32; width: Math.min(implicitWidth, n.width - 340); elide: Text.ElideRight; font.weight: Font.DemiBold; color: Look.ink; text: n.a ? n.a.title || n.a.text || "" : "" }
    Mono { id: value; x: Math.max(630, what.x + what.width + 30); base: 32; width: Math.min(implicitWidth, Math.max(0, right.x - x - 24)); elide: Text.ElideRight; color: n.tint; text: n.a ? [n.a.value || "", n.a.more || ""].filter(t => t).join("   ") : "" }
    Row {
        id: right
        x: n.width - 24 - width; height: parent.height; spacing: 34
        Mono { visible: n.more > 0; text: "AND " + n.more + " MORE"; color: n.tint; anchors.verticalCenter: parent.verticalCenter }
        Mono { visible: !!(n.a && n.a.since) && n.width > 1500; text: n.a ? "SINCE " + Qt.formatTime(new Date((n.a.since || 0) * 1000), "HH:mm") : ""; opacity: 0.85; anchors.verticalCenter: parent.verticalCenter }
        Mono { visible: n.act !== ""; text: "SUPER+A   " + n.act.toUpperCase(); anchors.verticalCenter: parent.verticalCenter }
        Mono { visible: n.hides && n.act === ""; text: "SUPER+I   HIDE"; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { anchors.fill: parent; enabled: n.alarm; onClicked: n.clicked() }
}
