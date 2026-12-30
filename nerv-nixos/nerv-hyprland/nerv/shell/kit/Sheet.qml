import QtQuick
import qs.kit
// Super+F1: all keys, and what the large characters mean. Any key closes it.
Item {
    id: s
    property var binds: []
    signal closed()
    focus: true
    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: s.closed()
    function combo(b) {
        const m = []; if (b.modmask & 64) m.push("Super"); if (b.modmask & 4) m.push("Ctrl"); if (b.modmask & 8) m.push("Alt"); if (b.modmask & 1) m.push("Shift");
        return m.concat([b.key === "space" ? "Space" : b.key]).join("+")
    }
    Rectangle { y: 44; width: parent.width; height: parent.height - 44; color: Look.bg; MouseArea { anchors.fill: parent; onClicked: s.closed() } }
    Page {
        id: page
        anchors.fill: parent
        Title { x: 300; base: page.head + 48; size: 60; text: "SHORTCUTS" }
        Rule { y: page.head + 74; width: page.wide }
        Grid {
            id: grid
            x: 24; y: page.head + 92; flow: Grid.TopToBottom; rows: Math.ceil(s.binds.length / columnsNow); columnSpacing: 24
            readonly property int columnsNow: page.tall ? 1 : 2
            readonly property real room: (page.high - y - 176) / Math.max(1, rows)
            Repeater {
                model: s.binds
                Item {
                    required property var modelData
                    width: (page.wide - 48) / grid.columnsNow - 24; height: Math.min(48, grid.room)
                    Mono { size: Math.min(24, grid.room * 0.72); text: s.combo(modelData); color: Look.num }
                    Mono { x: 330; width: parent.width - 330; elide: Text.ElideRight; size: Math.min(24, grid.room * 0.72); text: modelData.description.toLowerCase(); color: Look.ink }
                }
            }
        }
        Rule { y: page.high - 158; width: page.wide; opacity: 0.6 }
        Flow {
            x: 24; y: page.high - 146; width: page.wide - 48; spacing: 0
            Repeater {
                model: [["記憶", "memory"], ["描画", "graphics"], ["記録", "disk work"], ["演算", "processor"], ["注意", "warning"], ["警報", "alarm"], ["限界", "at its limit"], ["承認", "yes"], ["否決", "no"], ["増殖", "one grows"], ["喪失", "no memory"], ["破損", "damaged"], ["否定", "chip reset"], ["過熱", "too hot"], ["暴走", "runs wild"]]
                Row { required property var modelData; width: (page.wide - 48) / (page.tall ? 4 : 8); height: 48; spacing: 12; Title { size: 30; text: Look.tr(modelData[0]); color: Look.ok } Mono { size: 18; text: modelData[1]; color: Look.ink; anchors.verticalCenter: parent.verticalCenter } }
            }
        }
        Mono { x: 24; base: page.high - 14; size: 20; text: "ANY KEY CLOSES THIS SHEET"; opacity: 0.8 }
        Crt { width: page.wide; height: page.high }
    }
}
