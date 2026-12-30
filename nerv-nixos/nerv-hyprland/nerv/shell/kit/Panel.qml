import QtQuick
import qs.kit
// A list that grows out of the left edge, where the wall has its programs. Up and down choose, Enter takes it, Escape closes.
FocusScope {
    id: l
    property string kanji: ""
    property string title: ""
    property string under: ""
    property string corner: ""
    property color tint: Look.line
    property var rows: []                 // [[name, value], ...]
    property int pick: 0
    property var keys: []                 // the keys named at the bottom: [[key, what], ...]
    readonly property alias page: page
    readonly property real below: page.field + 24 + rows.length * 48      // the first free line
    default property alias inside: more.data
    signal closed()
    signal chosen()
    signal key(var event)
    focus: true
    Component.onCompleted: { forceActiveFocus(); if (Look.motion) come.start(); else col.x = 0 }
    Keys.onPressed: e => {
        e.accepted = true;
        if (e.key === Qt.Key_Escape) closed();
        else if (e.key === Qt.Key_Down) pick = Math.min(rows.length - 1, pick + 1);
        else if (e.key === Qt.Key_Up) pick = Math.max(0, pick - 1);
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !e.isAutoRepeat) chosen();
        else key(e);
    }
    Rectangle { y: 44; width: parent.width; height: parent.height - 44; color: "black"; opacity: 0.72; MouseArea { anchors.fill: parent; onClicked: l.closed() } }
    Page {
        id: page
        anchors.fill: parent
        Item {
            id: col
            x: -830; width: 830; height: page.high
            NumberAnimation { id: come; target: col; property: "x"; from: -830; to: 0; duration: 220; easing.type: Easing.OutCubic }
            Rectangle { y: page.roof; width: 830; height: page.high - page.roof; color: Look.bg; MouseArea { anchors.fill: parent } }
            Rectangle { x: 830; y: page.roof; width: 1.2; height: page.high - page.roof; color: Look.line; opacity: 0.9 }
            Title { visible: l.kanji !== ""; x: 20; base: page.head + 62; size: 104; text: l.kanji; color: l.tint }
            Title { x: 300; base: page.head + 58; size: 60; width: 500; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 30; text: l.title; color: l.tint }
            Mono { x: 300; base: page.head + 96; width: 490; elide: Text.ElideRight; text: l.under; color: Look.ink }
            Mono { x: 774 - width; base: page.head + 96; text: l.corner; opacity: 0.85 }
            Rule { y: page.field; width: 790 }
            Repeater {
                model: l.rows.length
                Item {
                    id: row
                    required property int index
                    readonly property bool on: index === l.pick
                    y: page.field + 24 + index * 48; width: 790; height: 42
                    Rectangle { anchors.fill: parent; color: Look.line; visible: row.on }
                    Mono { x: 300; base: 29; width: 470 - value.width; elide: Text.ElideRight; text: l.rows[row.index][0]; color: row.on ? Look.bg : Look.ink; font.weight: row.on ? Font.DemiBold : Font.Normal }
                    Mono { id: value; x: 774 - width; base: 29; text: l.rows[row.index][1] || ""; color: row.on ? Look.bg : Look.line; opacity: row.on ? 1 : 0.8 }
                    MouseArea { anchors.fill: parent; onClicked: { l.pick = row.index; l.chosen() } }
                }
            }
            Item { id: more; anchors.fill: parent }
            Column {
                x: 20; y: page.high - 32 - height; spacing: 4
                Repeater { model: l.keys; Item { required property var modelData; width: 780; height: 30; Mono { text: modelData[0]; color: Look.num } Mono { x: 170; text: modelData[1]; opacity: 0.85 } } }
            }
        }
    }
}
