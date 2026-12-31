import QtQuick
import qs.kit
// A filter from blocks: what, is, value. The values come from your own record. The command is written for you, and you can also type it.
Board {
    id: b
    property var ear: null
    property var s: null
    property int row: 0
    property int col: 0                       // 0 what, 1 is, 2 value, 3 the line below
    property int pick: 0                      // in the list of values
    property bool typed: false                // you wrote the command yourself
    readonly property var whats: [
        { name: "partner", from: "partner", ops: ["is", "is not"] }, { name: "door (TCP port)", from: "tcp", field: "tcp.port", ops: ["is", "is not", "is more than", "is less than"] },
        { name: "door (UDP port)", from: "udp", field: "udp.port", ops: ["is", "is not"] }, { name: "kind of talk", from: "", list: [["dns", "names"], ["tls", "web with a lock"], ["http", "web without a lock"], ["quic", "fast web, locked"], ["ssh", "work on another computer"], ["icmp", "are you there?"], ["arp", "who has this address?"], ["tcp", "everything with a greeting"], ["udp", "everything without a greeting"], ["mdns", "devices nearby"], ["ipp", "printing"], ["smb2", "shared folders"]], ops: ["is", "is not"] },
        { name: "name of the site", from: "site", ops: ["has the text"] }, { name: "size of the packet", from: "", field: "frame.len", list: [["1000", "bytes, large"], ["500", "bytes"], ["100", "bytes, small"]], ops: ["is more than", "is less than", "is"] },
        { name: "text inside", from: "", list: [["password", ""], ["user", ""], ["GET", ""], ["error", ""]], ops: ["has the text", "has not the text"] }]
    readonly property var blocks: ear ? ear.blocks : []
    readonly property var block: blocks[row] || blocks[0] || ({ what: 0, is: 0, value: "" })
    readonly property var kind: whats[block.what]
    readonly property var choices: kind.list ? kind.list.map(v => ({ v: v[0], name: v[1], n: null })) : (ear && ear.values[kind.from] || [])
    function change(k, v) { typed = false; ear.blocks = blocks.map((o, i) => i === row ? Object.assign({}, o, { [k]: v }, k === "what" ? { is: 0, value: "" } : {}) : o); if (k === "what") pick = 0 }
    function esc(t) { return '"' + t.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"' }
    function part(o) {
        const w = whats[o.what], op = w.ops[o.is], v = o.value.trim(); if (!v) return "";
        const sign = { "is": "==", "is not": "!=", "is more than": ">", "is less than": "<" }[op];
        if (w.from === "partner") return (v.indexOf(":") >= 0 ? "ipv6" : "ip") + ".addr " + sign + " " + v;
        if (w.field) return w.field + " " + sign + " " + v;
        if (w.name === "kind of talk") return (op === "is not" ? "!" : "") + v.toLowerCase();
        if (w.name === "name of the site") return "(tls.handshake.extensions_server_name contains " + esc(v) + " || dns.qry.name contains " + esc(v) + " || http.host contains " + esc(v) + ")";
        return (op === "has not the text" ? "!(frame contains " + esc(v) + ")" : "frame contains " + esc(v));
    }
    readonly property string made: { let out = ""; blocks.forEach(o => { const p = part(o); if (p) out = out ? (o.join === "or" || out.indexOf(" || ") > 0 && out[0] !== "(" ? "(" + out + ")" : out) + (o.join === "or" ? " || " : " && ") + p : p }); return out }
    readonly property string filter: line.text
    onMadeChanged: if (!typed) line.text = made
    readonly property string plain: { if (typed) return "Your own words, as Wireshark takes them."; let t = ""; blocks.forEach((o, i) => { if (!o.value.trim()) return; const w = whats[o.what], n = choicesName(w, o.value); t += (t ? " " + o.join + " the " : "Packets where the ") + w.name.replace(/ \(.*/, "") + " " + w.ops[o.is] + " " + n }); return t ? t + "." : "Choose a value, and the sentence stands here." }
    function choicesName(w, v) { const l = w.from ? ear.values[w.from] || [] : (w.list || []).map(x => ({ v: x[0], name: x[1] })), f = l.find(x => x.v === v); return w.from === "partner" && f && f.name ? f.name : w.from && f && f.name ? v + ", " + f.name : v }
    title: "Build a filter"; note: blocks.length + (blocks.length === 1 ? " block" : " blocks")
    advice: ear ? ear.note || "The blocks write the command. Read along, and you learn it without trying." : ""; tone: ear && ear.bad ? Look.bad : Look.line
    keys: [["ENTER", col === 2 && !own.live && choices.length ? "Take it" : "Show"], ["LEFT RIGHT", "Part"], ["UP DOWN", "Change"], ["TAB", "And"], ["DEL", "Remove"], ["ESC", "Back"]]
    onPress: k => s.act(k)
    function start() { line.text = made; s.rest(); col = 2; pick = 0 }
    function state2() { return { filter: filter, plain: plain, row: row, col: col, pick: pick, choices: choices.map(c => c.v), blocks: blocks } }
    function run() { if (filter.trim()) ear.show(filter.trim(), typed ? "Your filter" : plain.replace("Packets where the ", "").replace(/\.$/, "")); else ear.say("Choose a value first.") }
    function act(k) {
        if (line.live || own.live) {
            if (k === "ESC") s.rest();
            else if (k === "ENTER") { if (own.live) { change("value", own.text); s.rest() } else run() }
            else if (k === "UP" && line.live) { s.rest(); col = 2 }
            else if (k === "DOWN" && own.live) { s.rest(); pick = 0 }
            return true;
        }
        if (k === "LEFT" || k === "RIGHT") { col = (col + (k === "LEFT" ? 2 : 1)) % 3 }
        else if (k === "UP" || k === "DOWN") {
            const d = k === "UP" ? -1 : 1;
            if (col === 0) change("what", (block.what + d + whats.length) % whats.length);
            else if (col === 1) change("is", (block.is + d + kind.ops.length) % kind.ops.length);
            else if (pick + d < 0) { own.text = block.value; own.take() } else if (pick + d >= choices.length) line.take(); else pick += d;
        }
        else if (k === "ENTER") { if (col === 2 && choices[pick] && block.value !== choices[pick].v) change("value", choices[pick].v); else run() }
        else if (k === "TAB") { if (blocks.length < 4) { ear.blocks = blocks.concat([{ join: "and", what: 0, is: 0, value: "" }]); row = blocks.length - 1; col = 0; pick = 0 } }
        else if (k === "O" && row > 0) change("join", block.join === "or" ? "and" : "or");
        else if (k === "DEL") { if (blocks.length > 1) { ear.blocks = blocks.filter((o, i) => i !== row); row = Math.max(0, row - 1) } else change("value", ""); pick = 0 }
        else if (k >= "1" && k <= "4") { if (Number(k) <= blocks.length) row = Number(k) - 1 }
        else return ["B"].indexOf(k) >= 0;
        return true;
    }
    readonly property real x0: 84
    readonly property real w0: (inner.width - x0 - 24) * 0.32
    readonly property real w1: (inner.width - x0 - 24) * 0.2
    readonly property real w2: (inner.width - x0 - 28) * 0.48
    Mono { x: b.x0; base: 18; size: 19; text: "WHAT" } Mono { x: b.x0 + b.w0 + 12; base: 18; size: 19; text: "IS" } Mono { x: b.x0 + b.w0 + b.w1 + 24; base: 18; size: 19; text: "VALUE" }
    Column {
        id: stack
        y: 28; width: parent.width; spacing: 8
        Repeater {
            model: b.blocks.length
            Item {
                id: r
                required property int index
                readonly property var o: b.blocks[index] || ({ join: "and", what: 0, is: 0, value: "" })
                readonly property bool on: index === b.row
                width: parent.width; height: 56
                Rectangle { visible: r.on; width: 4; height: parent.height; color: Look.line }
                Word { x: 16; base: 37; size: 25; font.weight: Font.Medium; text: r.index ? r.o.join : "Show"; MouseArea { anchors.fill: parent; onClicked: { b.row = r.index; b.act("O") } } }
                component Slot: Rectangle {
                    id: slot
                    property string word: ""; property bool here: false; property bool dim: false
                    signal hit()
                    height: 52; color: here ? Qt.alpha(Look.num, 0.1) : "transparent"; border { width: here ? 2.4 : 1.2; color: here ? Look.num : Look.line }
                    Word { x: 14; base: 35; width: parent.width - 22; elide: Text.ElideRight; size: 26; font.weight: Font.Medium; text: slot.word; color: slot.here ? Look.num : slot.dim ? Look.line : Look.ink }
                    MouseArea { anchors.fill: parent; onClicked: slot.hit() }
                }
                Slot { x: b.x0; width: b.w0; word: b.whats[r.o.what].name; here: r.on && b.col === 0; onHit: { if (r.on && b.col === 0) b.act("DOWN"); b.row = r.index; b.col = 0 } }
                Slot { x: b.x0 + b.w0 + 12; width: b.w1; word: b.whats[r.o.what].ops[r.o.is]; here: r.on && b.col === 1; onHit: { if (r.on && b.col === 1) b.act("DOWN"); b.row = r.index; b.col = 1 } }
                Slot { x: b.x0 + b.w0 + b.w1 + 24; width: b.w2; word: r.o.value ? b.choicesName(b.whats[r.o.what], r.o.value) : "choose below"; dim: !r.o.value; here: r.on && b.col === 2; onHit: { b.row = r.index; b.col = 2 } }
            }
        }
    }
    Item {
        id: pool
        readonly property real from: stack.y + stack.height + 18
        x: b.x0 + b.w0 + b.w1 + 24; y: from; width: b.w2; height: Math.max(120, low.y - from - 14)
        Field { id: own; height: 44; hint: "or type a value"; onTyped: b.change("value", text) }
        ListView {
            y: 52; width: parent.width; height: parent.height - 52; clip: true; model: b.choices; currentIndex: b.pick; highlightMoveDuration: 0
            delegate: Item {
                id: c
                required property var modelData
                required property int index
                width: ListView.view.width; height: 34
                Rectangle { anchors.fill: parent; visible: c.index === b.pick && b.col === 2; color: Qt.alpha(Look.num, 0.13) }
                Word { x: 14; base: 25; width: parent.width - 100; elide: Text.ElideRight; size: 23; font.weight: Font.Medium; text: b.kind.from === "partner" && c.modelData.name ? c.modelData.name : c.modelData.v + (c.modelData.name ? ", " + c.modelData.name : ""); color: c.index === b.pick && b.col === 2 ? Look.num : Look.ink }
                Word { x: parent.width - width - 10; base: 25; size: 22; text: c.modelData.n === null ? "" : String(c.modelData.n) }
                MouseArea { anchors.fill: parent; onClicked: { b.col = 2; b.pick = c.index; b.change("value", c.modelData.v) } }
            }
        }
    }
    Column {
        y: pool.y; x: b.x0; width: b.w0 + b.w1 - 10; spacing: 8
        Mono { size: 19; text: "IN YOUR RECORD" }
        Word { width: parent.width; wrapMode: Text.Wrap; size: 23; font.weight: Font.Medium; text: "The values at the right come from the packets that you heard, the most frequent first." + (b.row > 0 ? " O changes between and and or." : "") }
    }
    Item {
        id: low
        y: parent.height - height; width: parent.width; height: 172
        Rule { width: parent.width; opacity: 0.7 }
        Mono { base: 30; size: 19; text: "IN WORDS" }
        Word { base: 66; width: parent.width; elide: Text.ElideRight; size: 29; text: b.plain; color: Look.ink }
        Mono { base: 100; size: 19; text: "IN WIRESHARK" }
        Field { id: line; y: 112; mono: true; hint: "ip.addr == 192.168.1.1"; onTyped: b.typed = true }
    }
    facts: Column {
        width: parent.width; spacing: 4
        Mono { size: 19; text: "EVERY FILTER IS ONE SENTENCE" }
        Repeater { model: [["ip.addr", "partner"], ["==", "is"], ["192.168.1.31", "which one"]]; Rectangle { required property var modelData; width: parent.width; height: 42; color: "transparent"; border { width: 1.2; color: Look.line } Mono { x: 14; base: 28; size: 19; text: modelData[0]; color: Look.num } Word { x: parent.width - width - 14; base: 29; size: 23; font.weight: Font.Medium; text: modelData[1] } } }
        Item { width: 1; height: 14 }
        Mono { size: 19; text: "THE ONLY SIGNS YOU NEED" }
        Repeater { model: [["==", "is"], ["!=", "is not"], [">   <", "more, less"], ["contains", "has this text"], ["&&", "and"], ["||", "or"], ["!", "not"]]; Fact { required property var modelData; name: modelData[0]; value: modelData[1]; tint: Look.ink } }
        Word { width: parent.width; wrapMode: Text.Wrap; topPadding: 14; size: 23; font.weight: Font.Medium; opacity: 0.85; text: "Without typing: look inside a packet, choose a value, and press + to keep only packets like it, or - to hide them." }
    }
}
