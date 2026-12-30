import QtQuick
import qs.kit
// The text of one channel, the channels of the server beside it.
Item {
    id: m
    property var talk
    property var app
    readonly property bool wide: width > 720
    readonly property real edge: wide ? 210 : 0
    function turn(step) { list.contentY = Math.max(list.originY, Math.min(list.originY + Math.max(0, list.contentHeight - list.height), list.contentY + step * list.height * 0.8)); list.stays = list.atYEnd }
    function when(iso) { const d = new Date(iso); if (isNaN(d)) return ""; return (d.toDateString() === new Date().toDateString() ? "" : Qt.formatDate(d, "d MMM ").toUpperCase()) + Qt.formatTime(d, "HH:mm") }

    // ---- the head ----
    Word { id: name; x: 28; base: 46; width: Math.min(implicitWidth, m.width * 0.45); elide: Text.ElideRight; size: 38; text: m.talk.nameOf(m.talk.channels, m.talk.channel); color: Look.num }
    Word { x: name.x + name.width + 18; base: 45; width: voice.x - x - 16; elide: Text.ElideRight; size: 25; font.weight: Font.Medium; text: m.talk.nameOf(m.talk.servers, m.talk.server); color: Look.ink }
    Word { id: voice; x: m.width - width - 26; base: 45; size: 23; font.letterSpacing: 2; text: m.talk.call === "" ? "" : m.talk.people.length + " IN VOICE"; color: Look.ok }
    Rule { x: 20; y: 64; width: m.width - 40 }

    // ---- the channels ----
    ListView {
        visible: m.wide; x: 16; y: 78; width: m.edge - 26; height: m.height - 78 - 84; clip: true; interactive: contentHeight > height; boundsBehavior: Flickable.StopAtBounds
        model: m.talk.channels; currentIndex: m.talk.channels.findIndex(c => c.id === m.talk.channel); highlightMoveDuration: 0
        delegate: Item {
            id: row
            required property var modelData
            readonly property bool on: modelData.id === m.talk.channel
            readonly property int fresh: m.talk.fresh[modelData.id] || 0
            width: ListView.view.width; height: 44
            Rectangle { y: 6; width: 5; height: 32; color: Look.num; visible: row.on }
            Word { x: 16; base: 31; width: parent.width - 20 - count.width; elide: Text.ElideRight; size: 26; font.weight: row.on || row.fresh ? Font.DemiBold : Font.Normal; text: row.modelData.name; color: row.on ? Look.num : Look.ink; opacity: row.on || row.fresh ? 1 : 0.65 }
            Word { id: count; x: parent.width - width; base: 31; size: 25; text: row.fresh ? row.fresh > 99 ? "99+" : row.fresh : ""; color: Look.num }
            MouseArea { anchors.fill: parent; onClicked: m.talk.choose(m.talk.channels.indexOf(row.modelData) - m.talk.channels.findIndex(c => c.id === m.talk.channel)) }
        }
    }
    Rectangle { visible: m.wide; x: m.edge; y: 78; width: 1.2; height: m.height - 78 - 84; color: Look.line; opacity: 0.5 }

    // ---- the messages ----
    ListView {
        id: list
        x: m.edge; y: 66; width: m.width - m.edge; height: m.height - 66 - 78; clip: true; boundsBehavior: Flickable.StopAtBounds
        model: m.talk.messages; reuseItems: false; cacheBuffer: 4000
        property bool stays: true             // at the end, as long as you do not scroll up
        onMovementEnded: stays = atYEnd
        onModelChanged: Qt.callLater(end)
        onContentHeightChanged: end()
        function end() { if (stays) positionViewAtEnd() }
        delegate: Item {
            id: one
            required property var modelData
            required property int index
            readonly property var past: index > 0 ? m.talk.messages[index - 1] : null
            readonly property bool head: !past || past.who !== modelData.who || Math.abs(new Date(modelData.time) - new Date(past.time)) > 600000
            readonly property var shot: m.talk.shots[modelData.id]
            width: ListView.view.width; height: body.height + (head ? 24 : 8)
            Rectangle { visible: one.modelData.hit; x: 1; y: one.head ? 14 : 2; width: parent.width - 1; height: body.height + 6; color: Look.alert; opacity: 0.16 }
            Rectangle { visible: one.modelData.hit; x: 1; y: one.head ? 14 : 2; width: 5; height: body.height + 6; color: Look.alert }
            Item {      // the person
                visible: one.head; x: 20; y: 20; width: 52; height: 52
                Rectangle { anchors.fill: parent; color: "transparent"; border { width: 1.4; color: Look.line } Word { anchors.centerIn: parent; size: 30; text: one.modelData.name.slice(0, 1).toUpperCase() } visible: !face.visible }
                Image { id: face; anchors.fill: parent; source: m.talk.faces[one.modelData.who] || ""; visible: status === Image.Ready; smooth: true; asynchronous: true }
            }
            Column {
                id: body
                x: 90; y: one.head ? 16 : 4; width: parent.width - 90 - 26
                Item {
                    visible: one.head; width: parent.width; height: 34
                    Word { base: 25; size: 25; width: parent.width - 150; elide: Text.ElideRight; text: one.modelData.name; color: one.modelData.hit ? Look.alert : Look.num }
                    Mono { x: parent.width - width; base: 24; size: 17; text: m.when(one.modelData.time); opacity: 0.85 }
                }
                Word { visible: text !== ""; width: parent.width; wrapMode: Text.Wrap; size: 27; font.weight: Font.Normal; text: one.modelData.text; color: Look.ink }
                Image {
                    visible: status === Image.Ready; source: one.shot || ""; asynchronous: true; fillMode: Image.PreserveAspectFit; horizontalAlignment: Image.AlignLeft
                    width: Math.min(parent.width, 460, implicitWidth); height: visible ? Math.min(300, width * implicitHeight / Math.max(1, implicitWidth)) : 0
                    Rectangle { width: Math.min(parent.width, parent.paintedWidth); height: parent.height; color: "transparent"; border { width: 1.2; color: Look.line } }
                }
                Repeater { model: one.shot ? one.modelData.files.slice(1) : one.modelData.files; Mono { required property string modelData; width: body.width; elide: Text.ElideRight; size: 19; text: "FILE  " + modelData; topPadding: 4 } }
            }
        }
    }
    Word { visible: !m.talk.messages.length; x: m.edge + 90; y: 110; size: 27; font.weight: Font.Medium; text: !m.talk.channels.length ? "This server has no text channel." : "Nothing to read here."; color: Look.line }

    // ---- the foot ----
    Rule { x: 20; y: m.height - 76; width: m.width - 40; opacity: 0.6 }
    Row { x: 28; y: m.height - 56; spacing: 10; visible: m.wide && m.talk.speaker !== ""; Rectangle { width: 5; height: 28; color: Look.ok } Word { width: Math.min(implicitWidth, m.edge + 40); elide: Text.ElideRight; size: 24; text: m.talk.speaker; color: Look.ok } }
    Row {
        x: m.width - width - 26; y: m.height - 58; spacing: 26
        Key { cap: 0; press: "R"; word: "Answer in Discord"; onClicked: m.talk.answer() }
        Key { cap: 0; press: "↑ ↓"; word: "Channel"; visible: m.width > 560; onClicked: m.talk.choose(1) }
        Key { cap: 0; press: "V"; word: "Call"; visible: m.width > 460; onClicked: m.talk.part = "call" }
    }
}
