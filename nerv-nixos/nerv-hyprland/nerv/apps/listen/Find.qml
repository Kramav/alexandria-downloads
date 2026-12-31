import QtQuick
import qs.kit
// You say it in your words, and the commands that fit stand there with the number of packets they would show.
Board {
    id: b
    property var ear: null
    property var s: null
    property int at: 0
    readonly property var starts: ["slow", "lost", "password", "website", "name", "who", "new device", "scan", "error", "printer"]
    function fit(text) {
        const w = text.toLowerCase().split(/\s+/).filter(v => v.length > 1);
        const all = ear ? ear.commands : [];
        if (!w.length) return all;
        // A command fits if each word stands somewhere in it. The ones that carry it in their own list of words come first.
        return all.map((c, i) => ({ c: c, i: i, p: w.reduce((n, v) => { const near = (" " + c.words).indexOf(" " + v) >= 0, far = (c.name + " " + c.more + " " + c.filter).toLowerCase().indexOf(v) >= 0; return n < 0 || !near && !far ? -1 : n + (near ? 2 : 1) }, 0) })).filter(r => r.p > 0).sort((x, y) => y.p - x.p || x.i - y.i).map(r => r.c);
    }
    readonly property var found: { const l = fit(field.text), n = c => ear.counts[c.filter]; return l.filter(c => n(c) !== 0).concat(l.filter(c => n(c) === 0)) }
    readonly property var chosen: found[at] || null
    onFoundChanged: at = 0
    title: "Find a command"; note: ear && ear.sum.packets ? s.many(ear.sum.packets) + " packets" : ""
    advice: ear ? ear.note || (chosen ? "Enter shows these packets. You type no command." : "No command fits. Try one of the words at the right, or build a filter with Tab.") : ""
    keys: [["ENTER", "Show"], ["UP DOWN", "Choose"], ["TAB", "Build a filter"], ["ESC", "Back"]]
    onPress: k => s.act(k)
    function start() { field.all() }
    function state2() { return { found: found.map(c => c.filter), at: at } }
    function act(k) {
        if (k === "UP" || k === "DOWN") at = Math.max(0, Math.min(found.length - 1, at + (k === "UP" ? -1 : 1)));
        else if (k === "ENTER") { if (chosen) ear.show(chosen.filter, chosen.name) }
        else if (k === "TAB") ear.build();
        else if (k === "ESC") return false;
        return true;                                   // letters belong to the line
    }
    Mono { size: 19; text: "SAY IT IN YOUR WORDS" }
    Field { id: field; y: 32; hint: "slow, password, printer, ..."; count: b.found.length + (b.found.length === 1 ? " command fits" : " commands fit") }
    Mono { x: parent.width - width - 14; y: 98; size: 17; text: "IN YOUR RECORD" }
    ListView {
        y: 124; width: parent.width; height: parent.height - 126; clip: true
        model: b.found; currentIndex: b.at; highlightMoveDuration: 0
        delegate: Item {
            id: r
            required property var modelData
            required property int index
            readonly property var n: b.ear.counts[modelData.filter]
            width: ListView.view.width; height: 76
            Pick { width: parent.width - 90; height: 76; name: r.modelData.name; more: r.modelData.more; code: r.modelData.filter; on: r.index === b.at; faint: r.n === 0; onClicked: { if (b.at === r.index) b.act("ENTER"); else b.at = r.index } }
            Rectangle { visible: r.index === b.at; x: parent.width - 90; width: 90; height: 68; color: Qt.alpha(Look.line, 0.1) }
            Word { x: parent.width - width - 16; base: 46; size: 30; text: r.n === undefined ? "" : b.s.many(r.n); color: r.n ? Look.num : Look.line; opacity: r.n ? 1 : 0.6 }
        }
    }
    facts: Column {
        width: parent.width; spacing: 4
        Mono { size: 19; text: "WORDS YOU CAN SAY" }
        Repeater { model: b.starts; Fact { id: w; required property string modelData; name: modelData; value: { const n = b.fit(modelData).length; return n + (n === 1 ? " command" : " commands") } MouseArea { anchors.fill: parent; onClicked: { field.text = w.modelData; field.take() } } } }
        Word { width: parent.width; wrapMode: Text.Wrap; topPadding: 16; size: 23; font.weight: Font.Medium; opacity: 0.85; text: (b.ear ? b.ear.commands.length : 0) + " commands with plain names. Faint: nothing in your record fits, so you need not try it. All others stay in Wireshark." }
    }
}
