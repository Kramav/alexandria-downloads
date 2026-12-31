import QtQuick
import qs.kit
// The lessons. An answer is right when the packets say so: any filter that shows the same ones counts.
Board {
    id: b
    property var ear: null
    property var s: null
    property int hint: 0
    readonly property int n: ear ? ear.lesson : 0
    readonly property var l: ear && ear.lessons[n] || ({ title: "", say: "", like: "" })
    readonly property var task: l.task || null
    readonly property bool filters: !!task && !!task.filter
    readonly property bool done: !!ear && ear.learned.indexOf(n) >= 0
    readonly property bool good: !!ear && !!ear.answer && ear.answer.n === n && ear.answer.good
    title: "Lesson " + (n + 1) + ": " + l.title; note: ear ? (n + 1) + " of " + ear.lessons.length : ""
    advice: ear ? ear.note || "You can close the lesson at any time. It goes on where you stopped." : ""; tone: ear && ear.bad ? Look.bad : Look.line
    keys: (task ? [["ENTER", good ? "Next lesson" : "Check"], ["TAB", "Hint"]] : [["ENTER", "Next lesson"]]).concat([["PGUP PGDN", "Other lesson"]]).concat(task && !field.live ? [["P", "Practice record"], ["W", "In Wireshark"]] : [["ESC", task ? "Leave the line" : "Back"]])
    onPress: k => s.act(k)
    function start() { hint = 0; field.text = ""; ear.attempt(""); if (task) field.take(); else s.rest() }
    onNChanged: start()
    function state2() { return { typing: field.live, hint: hint, good: good, tried: ear.tried.total } }
    function turn(d) { ear.learn(n + d); }
    function act(k) {
        if (k === "PGUP" || k === "PGDN") turn(k === "PGUP" ? -1 : 1);
        else if (k === "ENTER") { if (!task) { ear.finish(n); if (n < ear.lessons.length - 1) turn(1); else ear.say("That was the last lesson.") } else if (good) { if (n < ear.lessons.length - 1) turn(1); else ear.say("That was the last lesson.") } else ear.check(field.text) }
        else if (k === "TAB" && task) { hint = Math.min(task.hints.length, hint + 1); field.take() }
        else if (k === "ESC" && field.live) s.rest();
        else if (field.live) return true;
        else if (k === "W") ear.send({ do: "wireshark", filter: filters ? field.text : "" });
        else if (k === "L") return true;
        else return false;
        return true;
    }
    Flickable {
        anchors.fill: parent; contentHeight: all.height; clip: true
        Column {
            id: all
            width: parent.width; spacing: 12
            Word { width: parent.width; wrapMode: Text.Wrap; size: 30; text: b.l.say; color: Look.ink }
            Word { width: parent.width; wrapMode: Text.Wrap; size: 24; font.weight: Font.Medium; text: b.l.like }
            // a talk
            Column {
                visible: !!b.l.rows; width: parent.width; topPadding: 6
                Repeater {
                    model: b.l.rows || []
                    Item {
                        id: st
                        required property var modelData
                        readonly property bool me: modelData[0] === 1
                        readonly property color c: modelData[1] === "locked" ? Look.ok : me ? Look.info : Look.line
                        readonly property real west: 120
                        readonly property real east: width - 230
                        width: parent.width; height: 54
                        Word { x: 0; base: 44; size: 24; text: st.me ? "you" : "they"; color: st.c }
                        Word { mid: (st.west + st.east) / 2; base: 30; size: 25; text: st.modelData[1]; color: Look.ink }
                        Rectangle { x: st.west; y: 38; width: st.east - st.west; height: 2; color: st.c }
                        Poly { readonly property real tipX: st.me ? st.east : st.west; readonly property real d: st.me ? -14 : 14; width: st.width; height: 54; points: [Qt.point(tipX, 39), Qt.point(tipX + d, 31), Qt.point(tipX + d, 47)]; fill: st.c }
                        Mono { x: st.east + 22; base: 45; size: 19; text: st.modelData[2]; color: Look.num }
                    }
                }
            }
            // the sentence
            Column {
                visible: !!b.l.blocks; spacing: 6; topPadding: 6
                Repeater { model: b.l.blocks || []; Row { id: bl; required property var modelData; required property int index; spacing: 12; Repeater { model: bl.modelData; Rectangle { required property string modelData; width: 230; height: bl.index ? 34 : 50; color: "transparent"; border { width: bl.index ? 0 : 1.6; color: Look.num } Mono { anchors.centerIn: parent; size: bl.index ? 19 : 22; text: modelData; color: bl.index ? Look.line : Look.num } } } } }
            }
            // the window of Wireshark in simple form
            Item {
                visible: b.l.panes === true; width: parent.width; height: visible ? 262 : 0
                component Pane: Rectangle { id: pane; property int no: 1; property color c: Look.line; property string head: ""; property string text: ""; color: Qt.alpha(c, 0.05); border { width: 2; color: c } Word { x: 14; base: 28; size: 24; text: pane.no + "  " + pane.head; color: pane.c } Word { x: 40; y: 32; width: parent.width - 52; wrapMode: Text.Wrap; size: 21; font.weight: Font.Medium; text: pane.text; color: Look.ink } }
                Pane { no: 1; c: Look.num; width: parent.width; height: 64; head: "The sieve"; text: "What you want to see. Green: understood. Red: a typing error." }
                Pane { no: 2; c: Look.info; y: 72; width: parent.width; height: 82; head: "The list"; text: "One line for each packet: when, from, to, what kind." }
                Pane { no: 3; c: Look.line; y: 162; width: parent.width * 0.56; height: 98; head: "The envelopes"; text: "The packet that you clicked, from the outer envelope to the letter." }
                Pane { no: 4; c: Look.ok; x: parent.width * 0.56 + 8; y: 162; width: parent.width * 0.44 - 8; height: 98; head: "The raw bytes"; text: "The same as numbers. You rarely need it." }
            }
            // steps
            Column { visible: !!b.l.points; width: parent.width; spacing: 6; Repeater { model: b.l.points || []; Row { required property string modelData; required property int index; width: parent.width; spacing: 14; Hex { r: 14; full: false; Word { anchors.centerIn: parent; size: 19; text: String(index + 1); color: Look.num } } Word { width: parent.width - 50; wrapMode: Text.Wrap; size: 25; font.weight: Font.Medium; text: modelData; color: Look.ink } } } }
            // your turn
            Rectangle {
                visible: !!b.task; width: parent.width; height: visible ? turnbox.height + 32 : 0; color: Qt.alpha(Look.line, 0.05); border { width: 1.4; color: b.good ? Look.ok : Look.line }
                Column {
                    id: turnbox
                    x: 22; y: 16; width: parent.width - 44; spacing: 8
                    Mono { size: 19; text: b.good ? "RIGHT" : "YOUR TURN"; color: b.good ? Look.ok : Look.line }
                    Word { width: parent.width; wrapMode: Text.Wrap; size: 28; text: b.task ? b.task.ask : ""; color: Look.ink }
                    Word { width: parent.width; wrapMode: Text.Wrap; size: 22; font.weight: Font.Medium; text: b.task ? b.task.tip : "" }
                    Field { id: field; height: 48; mono: true; hint: b.filters ? "your filter" : "your answer"; tint: b.good ? Look.ok : Look.line; count: b.filters || b.n === 0 || b.n === 10 ? "shows " + b.ear.tried.total + " of 185 packets" : ""; onTyped: { if (b.ear.answer) b.ear.answer = null; b.ear.attempt(b.filters || b.n === 10 && /[=.]/.test(text) ? text : "") } }
                    Word { width: parent.width; wrapMode: Text.Wrap; visible: text !== ""; size: 24; font.weight: Font.Medium; color: b.good ? Look.ok : Look.warn; text: { const a = b.ear && b.ear.answer; return !a || a.n !== b.n ? "" : a.good ? (b.filters ? "The packets agree. Enter goes on." : "Yes. Enter goes on.") : a.bad || a.text || "Not yet. Tab gives you a hint." } }
                    Repeater { model: b.task ? b.task.hints.slice(0, b.hint) : []; Word { required property string modelData; width: turnbox.width; wrapMode: Text.Wrap; size: 23; font.weight: Font.Medium; text: "Hint: " + modelData; color: Look.info } }
                    Column {
                        width: parent.width; visible: b.filters && field.text !== "" && !b.ear.tried.bad
                        Repeater { model: b.filters ? b.ear.tried.rows.slice(0, 4) : []; Item { id: hit; required property var modelData; width: turnbox.width; height: 27; Mono { base: 20; size: 17; text: hit.modelData.n; opacity: 0.8 } Mono { x: 60; base: 20; size: 17; width: 300; elide: Text.ElideRight; text: hit.modelData.from + " > " + hit.modelData.to; opacity: 0.8 } Word { x: 372; base: 20; size: 21; font.weight: Font.Medium; width: parent.width - 372; elide: Text.ElideRight; text: hit.modelData.text; color: b.s ? b.s.tone(hit.modelData.tone) : Look.ink } } }
                    }
                }
            }
        }
    }
    facts: Column {
        width: parent.width; spacing: 3
        Mono { size: 19; text: "LESSONS"; bottomPadding: 6 }
        Repeater {
            model: b.ear ? b.ear.lessons : []
            Item {
                id: le
                required property var modelData
                required property int index
                readonly property bool was: b.ear.learned.indexOf(index) >= 0
                width: parent.width; height: 40
                Rectangle { visible: le.index === b.n; anchors.fill: parent; color: Qt.alpha(Look.num, 0.12) }
                Hex { x: 8; y: 10; r: 10; full: le.was; color: le.was ? Look.ok : le.index === b.n ? Look.num : Look.line }
                Word { x: 40; base: 28; width: parent.width - 44; elide: Text.ElideRight; size: 23; font.weight: Font.Medium; text: (le.index + 1) + "  " + le.modelData.title; color: le.index === b.n ? Look.num : le.was ? Look.ink : Look.line }
                MouseArea { anchors.fill: parent; onClicked: b.ear.learn(le.index) }
            }
        }
        Mono { size: 19; topPadding: 16; text: "YOU KNOW NOW"; visible: b.ear && b.ear.learned.length > 0 }
        Repeater { model: b.ear ? b.ear.learned.map(i => b.ear.lessons[i]).filter(l => l && l.know).slice(-5) : []; Mono { required property var modelData; width: parent.width; elide: Text.ElideRight; size: 18; text: modelData.know; color: Look.ok } }
    }
}
