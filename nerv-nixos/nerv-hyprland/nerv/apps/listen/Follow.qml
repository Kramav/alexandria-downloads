import QtQuick
import qs.kit
// A talk put together again: what both sides said.
Board {
    id: b
    property var ear: null
    property var s: null
    title: "What they said"; note: ear ? ear.listTitle : ""
    advice: !ear ? "" : ear.note || (ear.text.locked ? "This talk is locked. You see only noise, and so does everyone on the way." : "Everyone on the way could read this too.")
    tone: ear && ear.text.locked ? Look.ok : Look.warn
    keys: [["UP DOWN", "Move"], ["W", "In Wireshark"], ["L", "Lessons"], ["ESC", "Back"]]
    onPress: k => s.act(k)
    function act(k) { if (["UP", "DOWN", "PGUP", "PGDN"].indexOf(k) < 0) return false; const d = { UP: -80, DOWN: 80, PGUP: -list.height, PGDN: list.height }[k]; list.contentY = Math.max(0, Math.min(Math.max(0, list.contentHeight - list.height), list.contentY + d)); return true }
    ListView {
        id: list
        anchors.fill: parent; clip: true; model: b.ear ? b.ear.text.lines : []
        delegate: Item {
            id: l
            required property var modelData
            width: ListView.view.width; height: Math.max(30, t.implicitHeight + 4)
            Rectangle { width: 4; height: parent.height; color: l.modelData.me ? Look.info : Look.line }
            Mono { id: t; x: 20; y: 2; width: parent.width - 26; wrapMode: Text.WrapAnywhere; size: 20; text: l.modelData.text; color: b.ear.text.locked ? Look.line : /passw|authorization|user(name)?=/i.test(l.modelData.text) ? Look.bad : l.modelData.me ? Look.info : Look.ink }
        }
    }
    Word { visible: !!b.ear && !b.ear.text.lines.length; y: 20; size: 28; font.weight: Font.Medium; color: Look.ink; text: "No text in this talk." }
    facts: Column {
        width: parent.width; spacing: 4
        Mono { size: 19; text: "WHO SPEAKS" }
        Row { spacing: 12; Rectangle { width: 4; height: 32; color: Look.info } Word { size: 24; font.weight: Font.Medium; text: "this computer"; color: Look.info } }
        Row { spacing: 12; Rectangle { width: 4; height: 32; color: Look.line } Word { size: 24; font.weight: Font.Medium; text: b.ear ? b.ear.title(b.ear.row && b.ear.row.me ? b.ear.row.to : b.ear.row ? b.ear.row.from : "") : ""; color: Look.ink } }
        Item { width: 1; height: 18 }
        Mono { size: 19; text: "THE SAME IN WIRESHARK" }
        Mono { width: parent.width; wrapMode: Text.Wrap; size: 19; text: "right click on a packet, Follow, TCP Stream"; color: Look.ink }
        Word { width: parent.width; wrapMode: Text.Wrap; topPadding: 14; size: 23; font.weight: Font.Medium; opacity: 0.85; text: "A dot stands for a sign that is not a letter. Lines with a password are red." }
    }
}
