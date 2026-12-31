import QtQuick
import qs.kit
// The packets of one talk or of one filter, as sentences between two sides. The right column opens the chosen one.
Board {
    id: b
    property var ear: null
    property var s: null
    property bool deep: false                  // the keys move in the layers, not in the list
    property int spot: 0
    readonly property bool talk: !!ear && ear.listTitle !== "" && ear.talks.length > 0 && ear.talks.some(t => t.filter === ear.list.filter)
    readonly property var rows: { const out = []; (ear ? ear.layers : []).forEach((l, i) => { out.push({ layer: true, text: l.name, filter: l.id !== "frame" ? l.id : "", i: i }); if (i === open) l.fields.forEach(f => out.push(f)) }); return out }
    property int open: -1
    title: ear ? ear.listTitle : ""; note: !ear ? "" : ear.loads ? "reads" : talk ? "talk " + (ear.talk + 1) + " of " + ear.talks.length : s.many(ear.list.total) + (ear.list.total === 1 ? " packet" : " packets")
    advice: !ear ? "" : ear.note || (deep ? "+ keeps only packets like this, - hides them." : ear.list.total > 300 && !talk ? "The first 300 of " + ear.list.total + " packets. W shows all in Wireshark." : talk ? "Greeting first, then the content. Behind a lock you see only size and time." : "")
    tone: ear && ear.bad ? Look.bad : Look.line
    keys: deep ? [["UP DOWN", "Value"], ["ENTER", "Open"], ["+", "Only these"], ["-", "Hide these"], ["C", "Copy the filter"], ["ESC", "Back to the list"]] : [["UP DOWN", "Packet"]].concat(talk && ear.talks.length > 1 ? [["LEFT RIGHT", "Other talk"]] : []).concat([["F", "Follow the text"], ["ENTER", "Look inside"], ["/", "Find a command"], ["W", "In Wireshark"], ["ESC", "Back"]])
    onPress: k => s.act(k)
    readonly property string value: rows[spot] ? rows[spot].filter || "" : ""
    function act(k) {
        if (deep) {
            if (k === "ESC" || k === "LEFT") deep = false;
            else if (k === "UP" || k === "DOWN") spot = Math.max(0, Math.min(rows.length - 1, spot + (k === "UP" ? -1 : 1)));
            else if (k === "ENTER") { if (rows[spot] && rows[spot].layer) { const i = rows[spot].i; open = open === i ? -1 : i; spot = i } }
            else if ((k === "+" || k === "-") && value) { const f = ear.list.filter, v = k === "+" ? value : "!(" + value + ")"; deep = false; ear.show(f && !talk ? "(" + f + ") && " + v : v, k === "+" ? "Only: " + value : "Without: " + value) }
            else if (k === "C" && value) ear.copy(value);
            else if (["+", "-", "C"].indexOf(k) >= 0) ear.say("This line has no filter. Choose another one.");
            else return false;
            return true;
        }
        if (k === "UP" || k === "DOWN") ear.choose(ear.at + (k === "UP" ? -1 : 1));
        else if (k === "PGUP" || k === "PGDN") ear.choose(ear.at + (k === "PGUP" ? -8 : 8));
        else if ((k === "LEFT" || k === "RIGHT") && talk) ear.hearTalk(ear.talk + (k === "LEFT" ? -1 : 1));
        else if (k === "F") { if (ear.row && ear.row.way) ear.follow(); else ear.say("This packet stands alone. There is no text to follow.") }
        else if (k === "ENTER") { if (narrow) ear.say("Make the window wider to look inside a packet."); else if (rows.length) { deep = true; open = ear.layers.length - 1; spot = open } }
        else return false;
        return true;
    }
    readonly property real west: inner.width * 0.13
    readonly property real east: inner.width * 0.76
    Mono { visible: b.talk; x: b.west - 40; base: 20; size: 19; text: "THIS COMPUTER"; color: Look.info }
    Mono { visible: b.talk; x: b.east - width + 40; base: 20; size: 19; text: b.ear ? b.ear.title(b.ear.who).toUpperCase() : "" }
    ListView {
        id: list
        y: 32; width: parent.width; height: parent.height - 34; clip: true
        model: b.ear ? b.ear.list.rows : []
        currentIndex: b.ear ? b.ear.at : 0; highlightMoveDuration: 0; onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property var d: modelData
            readonly property bool on: b.ear && index === b.ear.at
            readonly property color c: d.tone === "bad" ? Look.bad : d.tone === "locked" ? Look.ok : d.me ? Look.info : Look.line
            width: ListView.view.width; height: 60
            Rectangle { visible: row.on; width: parent.width; height: 56; color: Qt.alpha(row.d.tone === "bad" ? Look.bad : Look.num, 0.12); Rectangle { width: 4; height: parent.height; color: row.d.tone === "bad" ? Look.bad : Look.num } }
            Mono { x: 12; base: 44; size: 17; text: row.d.t.toFixed(3); opacity: 0.8 }
            Rectangle { x: b.west; width: 1.2; height: 60; color: Look.info; opacity: 0.35 }
            Rectangle { x: b.east; width: 1.2; height: 60; color: Look.line; opacity: 0.35 }
            Word { mid: (b.west + b.east) / 2; base: 28; size: 25; width: Math.min(implicitWidth, b.east - b.west - 24); elide: Text.ElideRight; text: row.d.text + (row.d.more && row.d.tone === "locked" ? ", " + (row.d.more + 1) + " packets" : ""); color: row.on ? Look.num : row.d.tone === "plain" ? Look.ink : row.c }
            Rectangle { x: b.west + 8; y: 38; width: b.east - b.west - 16; height: row.on ? 3 : 2; color: row.c }
            Poly { readonly property real tipX: row.d.me ? b.east - 6 : b.west + 6; readonly property real d: row.d.me ? -14 : 14; width: row.width; height: 60; points: [Qt.point(tipX, 39), Qt.point(tipX + d, 31), Qt.point(tipX + d, 47)]; fill: row.c }
            Mono { x: b.east + 16; base: 28; size: 17; width: row.width - x - 6; elide: Text.ElideRight; text: row.d.kind; color: row.on ? Look.num : Look.line }
            Mono { x: b.east + 16; base: 50; size: 17; width: row.width - x - 6; elide: Text.ElideRight; text: (b.talk ? "" : (row.d.me ? row.d.to : row.d.from) + " ") + (b.s ? b.s.big(row.d.size) : ""); opacity: 0.75 }
            MouseArea { anchors.fill: parent; onClicked: { b.deep = false; b.ear.choose(row.index) } }
        }
    }
    Word { visible: !!b.ear && !b.ear.loads && (!b.ear.list.rows.length); y: 60; width: parent.width; wrapMode: Text.Wrap; size: 28; font.weight: Font.Medium; color: b.ear && b.ear.list.bad ? Look.bad : Look.ink; text: !b.ear ? "" : b.ear.list.bad || (b.ear.sum.packets ? "Nothing in your record fits. For some questions, that is good news." : "There is no record yet.") }
    facts: Item {
        anchors.fill: parent
        Mono { base: 24; size: 22; font.weight: Font.DemiBold; text: b.ear && b.ear.row ? "PACKET " + b.ear.row.n + (b.ear.row.more ? " AND " + b.ear.row.more + " LIKE IT" : "") : "" }
        Word { base: 56; width: parent.width; elide: Text.ElideRight; size: 24; font.weight: Font.Medium; color: Look.ink; text: b.ear && b.ear.row ? b.ear.row.info : "" }
        Mono { base: 100; size: 19; text: "LAYERS, FROM THE OUTSIDE"; color: b.deep ? Look.num : Look.line }
        ListView {
            y: 114; width: parent.width; height: parent.height - 114 - low.height - 16; clip: true
            model: b.rows; currentIndex: b.spot; highlightMoveDuration: 0
            delegate: Item {
                id: f
                required property var modelData
                required property int index
                readonly property bool on: b.deep && index === b.spot
                width: ListView.view.width; height: modelData.layer ? 42 : 27
                Rectangle { visible: f.on || f.modelData.layer === true; x: f.modelData.layer ? f.modelData.i * 7 : 0; width: parent.width - x; height: parent.height - (f.modelData.layer ? 6 : 0); color: f.on ? Qt.alpha(Look.num, 0.16) : "transparent"; border { width: f.modelData.layer ? 1.4 : 0; color: f.on ? Look.num : Look.line } }
                Word { visible: f.modelData.layer === true; x: 12 + (f.modelData.i || 0) * 7; base: 26; width: parent.width - x - 8; elide: Text.ElideRight; size: 21; font.weight: Font.Medium; text: f.modelData.layer ? f.modelData.text : ""; color: f.on ? Look.num : Look.ink }
                Mono { visible: !f.modelData.layer; x: 16; base: 20; width: parent.width - 20; elide: Text.ElideRight; size: 16; text: f.modelData.layer ? "" : f.modelData.text; color: f.on ? Look.num : f.modelData.filter ? Look.ink : Look.line }
                MouseArea { anchors.fill: parent; onClicked: { b.deep = true; b.spot = f.index; if (f.modelData.layer) b.act("ENTER") } }
            }
        }
        Column {
            id: low
            y: parent.height - height; width: parent.width; spacing: 4
            Mono { size: 19; text: b.deep ? "THIS VALUE AS A FILTER" : "THE FILTER OF THIS PAGE" }
            Mono { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; size: 18; text: b.deep ? b.value || "no filter for this line" : b.ear ? b.ear.list.filter || "none: all packets" : ""; color: Look.ink }
        }
    }
}
