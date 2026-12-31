import QtQuick
import qs.kit
// Who this computer talks to: one line for each partner.
Board {
    id: b
    property var ear: null
    property var s: null
    readonly property var p: ear ? ear.partner : null
    readonly property color shade: !p ? Look.line : p.lock === "open" ? Look.bad : Look.line
    title: "Who does this computer talk to?"; note: ear ? ear.sum.count + (ear.sum.count === 1 ? " partner" : " partners") : ""
    advice: ear ? ear.note : ""; tone: ear && ear.bad ? Look.bad : Look.line
    keys: [["ENTER", "Hear the talk"], ["SPACE", ear && ear.live ? "Stop" : ear && ear.source === "practice" ? "Listen live" : "Listen again"], ["/", "Find a command"], ["B", "Build a filter"], ["L", "Lessons"], ["W", "In Wireshark"], ["S", "Save"], ["ESC", "Back"]]
    onPress: k => s.act(k)
    function act(k) {
        const rows = ear.sum.rows, i = rows.findIndex(r => r.ip === ear.who);
        if (k === "UP" || k === "DOWN") { if (rows.length) ear.who = rows[Math.max(0, Math.min(rows.length - 1, i + (k === "UP" ? -1 : 1)))].ip }
        else if (k === "ENTER") { if (p) ear.hear(p.ip) }
        else if (k === "SPACE") { if (ear.live) ear.stop(); else ear.listen() }
        else return false;
        return true;
    }
    readonly property real c1: inner.width * 0.4
    readonly property real c2: inner.width * 0.6
    Mono { base: 20; size: 19; text: "PARTNER" } Mono { x: b.c1; base: 20; size: 19; text: "PROGRAM" } Mono { x: b.c2; base: 20; size: 19; text: b.ear && b.ear.live ? "NOW" : "HOW MUCH" } Mono { x: parent.width - 150 - width; base: 20; size: 19; text: "SIZE" } Mono { x: parent.width - width; base: 20; size: 19; text: "LOCK" }
    ListView {
        id: list
        y: 32; width: parent.width; height: parent.height - 40 - tell.height; clip: true
        model: b.ear ? b.ear.sum.rows.length : 0      // the number only: the rows change each second and must not jump
        currentIndex: b.ear ? b.ear.sum.rows.findIndex(r => r.ip === b.ear.who) : -1; highlightMoveDuration: 0
        delegate: Item {
            id: row
            required property int index
            readonly property var d: b.ear && b.ear.sum.rows[index] || ({ ip: "", name: "", program: "", size: 0, now: 0, lock: "", kind: "" })
            readonly property bool on: b.ear && d.ip === b.ear.who
            readonly property color tint: d.lock === "open" ? Look.bad : Look.line
            readonly property int lit: d.now > 0 ? Math.max(1, Math.min(10, Math.round(Math.log(d.now) / Math.LN10 * 10 / 7))) : 0       // 10 cells: 10 MB in a second
            width: ListView.view.width; height: 66
            Rectangle { visible: row.on; width: parent.width; height: 60; color: Qt.alpha(row.tint, 0.13); Rectangle { width: 4; height: parent.height; color: row.tint } }
            Word { x: 18; base: 30; size: 27; width: b.c1 - 30; elide: Text.ElideRight; text: row.d.name || row.d.ip; color: row.d.lock === "open" ? Look.bad : Look.ink }
            Mono { x: 18; base: 53; size: 17; width: b.c1 - 30; elide: Text.ElideRight; text: row.d.name ? row.d.ip : "no name was asked for"; opacity: 0.8 }
            Word { x: b.c1; base: 40; size: 25; font.weight: Font.Medium; width: b.c2 - b.c1 - 12; elide: Text.ElideRight; text: row.d.program || "not known"; color: row.d.program ? Look.ink : Look.line; opacity: row.d.program ? 1 : 0.7 }
            Row { x: b.c2; y: 24; spacing: 2; Repeater { model: 10; Hex { required property int index; r: 6.6; full: index < row.lit; color: row.tint; opacity: full ? 1 : 0.35 } } }
            Word { x: parent.width - 150 - width; base: 40; size: 25; text: b.s ? b.s.big(row.d.size) : ""; color: Look.num }
            Word { x: parent.width - width - 14; base: 40; size: 25; text: row.d.lock === "small" ? "open, names" : row.d.lock || "not known"; color: row.d.lock === "open" ? Look.bad : row.d.lock === "locked" ? Look.ok : row.d.lock === "small" ? Look.warn : Look.line }
            Rule { y: 62; width: parent.width; opacity: 0.35 }
            MouseArea { anchors.fill: parent; onClicked: { if (row.on) b.ear.hear(row.d.ip); else b.ear.who = row.d.ip } }
        }
    }
    Word { visible: !!b.ear && !b.ear.sum.rows.length; y: 60; size: 28; font.weight: Font.Medium; color: Look.ink; text: b.ear && b.ear.live ? "It listens. Nobody spoke yet." : "Nothing was heard. Press Space to listen, or P for the practice record." }
    Rectangle {
        id: tell
        visible: !!b.p && b.p.why !== "" && b.mh > 400; y: parent.height - height; width: parent.width; height: visible ? 168 : 0
        readonly property color c: b.p && b.p.lock === "open" ? Look.bad : Look.warn
        color: Qt.alpha(c, 0.07)
        Rectangle { width: parent.width; height: 1.6; color: tell.c }
        Mono { x: 16; base: 32; size: 19; color: tell.c; text: b.p ? (b.p.name || b.p.ip).toUpperCase() + ", " + b.p.kind + " WITHOUT A LOCK" : "" }
        Word { x: 16; base: 70; width: parent.width - 32; elide: Text.ElideRight; size: 29; color: Look.ink; text: b.p ? b.p.why : "" }
        Mono { x: 16; base: 114; size: 19; text: "WHAT YOU CAN DO" }
        Word { x: 16; base: 148; width: parent.width - 32; elide: Text.ElideRight; size: 25; font.weight: Font.Medium; color: Look.ink; text: b.p ? b.p.do : "" }
    }
    facts: Column {
        id: side
        width: parent.width; spacing: 4
        readonly property var n: b.ear ? b.ear.sum : ({ packets: 0, size: 0, locked: 0, secs: 0, missed: 0, rows: [] })
        readonly property real part: n.size ? n.locked / n.size : 0
        Item { width: parent.width; height: 44; Mono { base: 30; size: 19; text: b.ear && b.ear.live ? "LISTENS" : b.ear && b.ear.source === "practice" ? "PRACTICE RECORD" : "STOPPED" } Word { x: parent.width - width; base: 32; size: 36; text: b.s ? b.s.clock(side.n.secs) : ""; color: Look.num } }
        Grid { columns: 24; spacing: 2; Repeater { model: 120; Hex { required property int index; r: 7.2; readonly property bool lit: index < Math.round(side.part * 120); full: lit; color: lit ? Look.ok : Look.line; opacity: lit ? 1 : 0.3 } } }
        Word { size: 23; font.weight: Font.Medium; text: Math.floor(side.part * 100) + "% of the traffic is locked"; opacity: 0.9 }
        Item { width: 1; height: 12 }
        Mono { size: 19; text: "HEARD" }
        Fact { name: "Packets"; value: b.s ? b.s.many(side.n.packets) : "" }
        Fact { name: "Size"; value: b.s ? b.s.big(side.n.size) : "" }
        Fact { visible: side.n.missed > 0; name: "Missed"; value: String(side.n.missed); tint: Look.warn }
        Fact { name: "Partners without a lock"; value: String(side.n.rows.filter(r => r.lock === "open").length); tint: side.n.rows.some(r => r.lock === "open") ? Look.bad : Look.ok }
        Item { width: 1; height: 12 }
        Mono { size: 19; text: "THE SAME IN WIRESHARK" }
        Mono { size: 19; text: "Statistics, Conversations"; color: Look.ink }
        Item { width: 1; height: 12 }
        Mono { size: 19; text: "FILTER" }
        Mono { width: parent.width; wrapMode: Text.Wrap; size: 19; text: b.s ? b.s.filterNow : ""; color: Look.ink }
        Word { width: parent.width; wrapMode: Text.Wrap; topPadding: 12; size: 22; font.weight: Font.Medium; opacity: 0.8; text: "The program name comes from this computer, not from the packets. Programs of the system and very short talks stay not known." }
    }
}
