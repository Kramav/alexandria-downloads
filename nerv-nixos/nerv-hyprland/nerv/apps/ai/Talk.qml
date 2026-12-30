import QtQuick
import qs.kit
// The work on the left, the facts on the right, and a red band when it asks for your permission.
FocusScope {
    id: v
    property var ai
    property var app
    focus: true
    readonly property bool wide: width > 1240
    readonly property real rx: wide ? width - 560 : width        // where the facts begin
    readonly property bool empty: rows.count === 0             // not ai.items: that list grows without a sign
    readonly property bool none: ai.known && ai.partners.length === 0
    property string mode: "say"                                  // say, why (the reason of a refusal), folder, model
    readonly property bool asks: ai.ask !== null && mode !== "why"
    function state() { return { mode: mode, empty: empty, ready: band.ready, whole: band.whole, text: input.text, shown: list.count, choice: picks.length } }

    function set(m, text) { mode = m; input.text = text || ""; input.cursorPosition = input.text.length; input.forceActiveFocus(); if (m === "model") { ai.models = []; pick = 0; ai.tell({ do: "models" }) } }
    function send() {
        const t = input.text.trim();
        if (mode === "why") { ai.answer("no", t); set("say", kept); kept = "" }
        else if (mode === "folder") { ai.tell({ do: "folder", folder: t }); set("say") }
        else if (mode === "model") { const m = picks[pick]; if (m) { ai.tell({ do: "model", partner: m.partner, model: m.name }); set("say") } }
        else if (t !== "" && ai.state === "idle") { ai.say(t); input.text = "" }
    }
    property string kept: ""                                     // what you had written when the question came
    property int pick: 0
    readonly property var picks: { const w = mode === "model" ? input.text.toLowerCase().split(/\s+/) : []; return ai.models.filter(m => w.every(x => (m.partner + " " + m.name).toLowerCase().indexOf(x) >= 0)) }
    onPicksChanged: pick = 0

    // Every key comes here first, before the text line: that one would take Enter and the arrows for itself.
    Keys.onPressed: e => press(e)
    function press(e) {
        const k = e.key, ctrl = e.modifiers & Qt.ControlModifier, enter = k === Qt.Key_Return || k === Qt.Key_Enter;
        e.accepted = true;
        if (v.none) { if (k === Qt.Key_Escape) v.app.open = false; else if (enter && !e.isAutoRepeat) v.ai.setup(); return }
        if (ctrl && k === Qt.Key_N) v.ai.tell({ do: "new" });
        else if (ctrl && k >= Qt.Key_1 && k <= Qt.Key_9) v.ai.other(k - Qt.Key_1);
        else if (k === Qt.Key_PageUp || k === Qt.Key_PageDown) list.turn(k === Qt.Key_PageUp ? -1 : 1);
        else if (v.asks) band.key(e);                            // nothing you type goes into the text line now
        else if (ctrl && k === Qt.Key_M) { if (v.ai.state === "idle") v.set("model") }
        else if (ctrl && k === Qt.Key_O) { if (v.empty) v.set("folder", v.ai.folder) }
        else if (k === Qt.Key_Escape) { if (v.mode === "why") { v.set("say", v.kept); v.kept = "" } else if (v.mode !== "say") v.set("say"); else if (v.ai.state === "works") v.ai.stop(); else v.app.open = false }
        else if (v.mode === "model" && (k === Qt.Key_Up || k === Qt.Key_Down)) v.pick = Math.max(0, Math.min(v.picks.length - 1, v.pick + (k === Qt.Key_Up ? -1 : 1)));
        else if (enter && !(e.modifiers & Qt.ShiftModifier)) { if (!e.isAutoRepeat) v.send() }
        else e.accepted = false;
    }
    Component.onCompleted: input.forceActiveFocus()
    Connections { target: v.ai; function onAskChanged() { if (!v.ai.ask && v.mode === "why") { v.set("say", v.kept); v.kept = "" } } function onAnother() { list.fill(); v.set("say") } function onAdded(n) { rows.append({ n: n }) } }

    // ---- the head ----
    Word { x: 48; base: 48; width: place.x - 70; elide: Text.ElideRight; size: 38; text: v.ai.title || "New talk"; color: Look.num }
    Mono { id: place; x: v.rx - 28 - width; base: 48; size: 20; width: Math.min(implicitWidth, v.rx * 0.45); elide: Text.ElideLeft; text: v.ai.folder }
    Rule { x: 48; y: 66; width: v.rx - 76; opacity: 0.6 }
    Rectangle { visible: v.wide; x: v.rx; y: 20; width: 1.2; height: v.height - 40; color: Look.line; opacity: 0.5 }

    // ---- the work ----
    ListModel { id: rows }
    ListView {
        id: list
        x: 48; y: 70; width: v.rx - 76; height: Math.max(80, (v.ai.ask ? v.height - (v.wide ? 0 : 50) - 72 - band.tall : foot.y) - 82); clip: true; boundsBehavior: Flickable.StopAtBounds; model: rows; cacheBuffer: 3000
        property bool stays: true
        function fill() { rows.clear(); const n = v.ai.items.length; for (let i = Math.max(0, n - 300); i < n; i++) rows.append({ n: i }); stays = true; Qt.callLater(end) }
        function end() { if (stays) positionViewAtEnd() }
        function turn(step) { contentY = Math.max(originY, Math.min(originY + Math.max(0, contentHeight - height), contentY + step * height * 0.8)); stays = atYEnd }
        Component.onCompleted: fill()
        onContentHeightChanged: end()
        onHeightChanged: end()
        onMovementEnded: stays = atYEnd
        delegate: Item {
            id: row
            required property int n
            property var item: v.ai.items[n] || ({ kind: "" })
            Connections { target: v.ai; function onChanged(k) { if (k === row.n) row.item = Object.assign({}, v.ai.items[k]) } }
            readonly property string kind: item.kind
            width: ListView.view.width; height: (kind === "step" ? step.height : words.height) + (kind === "user" ? 40 : kind === "step" ? 8 : 18)
            Mono { visible: row.kind === "user"; base: 40; size: 18; text: row.item.time || ""; opacity: 0.8 }
            Column {
                id: words
                visible: row.kind !== "step"; x: 82; y: row.kind === "user" ? 14 : 8; width: row.width - x - 10; spacing: 8
                Repeater {      // three backquotes begin and end a piece of code
                    model: row.kind === "step" ? [] : row.kind === "say" ? (row.item.text || "").split("```") : [row.item.text || ""]
                    Item {
                        id: piece
                        required property string modelData
                        required property int index
                        readonly property bool code: index % 2 === 1
                        readonly property string body: code ? modelData.replace(/^[^\n]*\n/, "").replace(/\n$/, "") : modelData.trim()
                        visible: body !== ""; width: words.width; height: visible ? (code ? mono.height + 20 : plain.height) : 0
                        Word { id: plain; visible: !piece.code; width: parent.width; wrapMode: Text.Wrap; size: row.kind === "user" ? 30 : 28; font.weight: row.kind === "user" ? Font.DemiBold : Font.Normal; lineHeight: 1.05; text: piece.code ? "" : piece.body; color: row.kind === "error" ? Look.bad : row.kind === "note" ? Look.line : Look.ink }
                        Rectangle { visible: piece.code; width: 3; height: parent.height; color: Look.line; opacity: 0.6 }
                        Mono { id: mono; visible: piece.code; x: 18; y: 10; width: parent.width - 18; wrapMode: Text.Wrap; size: 20; text: piece.code ? piece.body : ""; color: Look.ink }
                    }
                }
            }
            Item {
                id: step
                visible: row.kind === "step"; width: row.width; height: 36 + diff.height + out.height
                readonly property color c: row.item.bad ? Look.bad : row.item.verb === "CHANGE" ? Look.warn : row.item.verb === "RUN" ? Look.num : Look.info
                Rectangle { y: 6; width: 4; height: 26; color: step.c }
                Mono { x: 18; base: 27; size: 20; font.weight: Font.DemiBold; text: row.item.verb || ""; color: step.c }
                Mono { x: 146; base: 27; size: 21; width: right.x - 160; elide: Text.ElideRight; text: (row.item.what || "").replace(/\n/g, "  "); color: Look.ink }
                Mono { id: right; x: parent.width - width - 10; base: 27; size: 19; text: row.item.right || ""; color: row.item.bad ? Look.bad : Look.line }
                Column {
                    id: diff
                    x: 82; y: 40; width: parent.width - 92; visible: (row.item.rows || []).length > 0; height: visible ? implicitHeight + 10 : 0
                    Repeater { model: row.item.rows || []; Mono { required property string modelData; width: diff.width; elide: Text.ElideRight; size: 20; text: modelData[0] + "   " + modelData.slice(1); color: modelData[0] === "+" ? Look.ok : modelData[0] === "-" ? Look.bad : Qt.alpha(Look.ink, 0.6) } }
                    Mono { visible: (row.item.left || 0) > 0; size: 19; text: "AND " + (row.item.left || 0) + " MORE LINES" }
                }
                Column {
                    id: out
                    x: 82; y: diff.y + diff.height; width: parent.width - 92; visible: (row.item.out || []).length > 0; height: visible ? implicitHeight + 10 : 0
                    Repeater { model: row.item.out || []; Mono { required property string modelData; width: out.width; elide: Text.ElideRight; size: 19; text: modelData; color: Look.ink; opacity: 0.85 } }
                }
            }
        }
        footer: Item {      // a sign that it works
            width: list.width; height: v.ai.state === "works" ? 44 : 6
            Row { visible: v.ai.state === "works"; x: 82; y: 14; spacing: 7; Repeater { model: 12; Rectangle { required property int index; width: 14; height: 14; color: Look.num; opacity: index === pulse.at % 12 ? 1 : index === (pulse.at + 11) % 12 ? 0.55 : 0.18 } } }
        }
    }
    Timer { id: pulse; property int at: 0; interval: 120; repeat: true; running: v.ai.state === "works" && v.app.seen && Look.motion; onTriggered: at++ }

    // ---- a new talk ----
    Item {
        visible: v.empty && v.ai.known && !v.none && v.mode !== "model"; x: 0; y: 0; width: v.rx; height: foot.y
        Title { mid: parent.width / 2; base: parent.height / 2; size: Math.min(150, parent.width / 5); text: Look.tr("対話"); color: Look.line }
        Word {
            x: 60; width: parent.width - 120; y: parent.height / 2 + 34; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; size: 28; font.weight: Font.Medium; color: Look.ink
            text: (v.ai.folder === "~" ? "It asks before it reads, changes or runs anything." : "It reads in " + v.ai.folder + " without a question. It asks before it changes or runs anything.") + "\nWhat you write and what it reads goes to " + v.ai.partner + "."
        }
    }
    // ---- no provider yet ----
    Item {
        visible: v.none; anchors.fill: parent; z: 5
        Rectangle { anchors.fill: parent; color: Look.bg }
        Title { mid: parent.width / 2; base: parent.height / 2 - 30; size: Math.min(150, parent.width / 4); text: Look.tr("待機"); color: Look.line }
        Word { y: parent.height / 2 + 10; width: parent.width; horizontalAlignment: Text.AlignHCenter; size: 36; text: "NO PROVIDER YET"; color: Look.ink }
        Word { x: 40; y: parent.height / 2 + 66; width: parent.width - 80; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; size: 26; font.weight: Font.Medium; text: "Choose one of 13, or give the address of another one. Its key goes into your password store."; color: Look.line }
        Key { x: (parent.width - width) / 2; y: parent.height / 2 + 170; press: "ENTER"; word: "Add a provider"; onClicked: v.ai.setup() }
    }

    // ---- the line that you write in ----
    Item {
        id: foot
        x: 0; width: v.rx; height: Math.max(64, Math.min(input.contentHeight, 200) + 34); y: v.height - height - (v.wide ? 8 : 58)
        Rule { x: 48; width: parent.width - 76; color: v.mode === "say" ? Look.line : Look.num; opacity: v.mode === "say" ? 0.6 : 1 }
        Mono { id: label; x: 48; base: 44; size: 20; text: ({ say: "", why: "WHY NOT", folder: "FOLDER", model: "MODEL" })[v.mode]; color: Look.num }
        Flickable {
            id: box
            x: label.text ? label.x + label.width + 24 : 48; y: 15; width: parent.width - x - 28; height: parent.height - 24; clip: true; contentHeight: input.contentHeight; interactive: contentHeight > height
            TextEdit {
                id: input
                width: box.width; height: Math.max(box.height, contentHeight); wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; focus: true; readOnly: v.asks
                font { family: Look.narrow; pixelSize: 28; weight: Font.Medium } color: Look.ink; selectionColor: Look.line; selectedTextColor: Look.bg; selectByMouse: true; renderType: Text.QtRendering
                Keys.priority: Keys.BeforeItem; Keys.onPressed: e => v.press(e)
                onCursorRectangleChanged: { const c = cursorRectangle; if (c.y < box.contentY) box.contentY = c.y; else if (c.y + c.height > box.contentY + box.height) box.contentY = c.y + c.height - box.height }
                cursorDelegate: Rectangle { width: 3; color: Look.num; visible: input.activeFocus && !v.asks; SequentialAnimation on opacity { running: Look.motion && v.app.seen; loops: Animation.Infinite; PropertyAction { value: 1 } PauseAnimation { duration: 600 } PropertyAction { value: 0.15 } PauseAnimation { duration: 500 } } }
            }
            Word { visible: input.text === ""; x: v.asks ? 0 : 10; size: 28; font.weight: Font.Medium; color: Look.line; text: v.mode === "why" ? "Write the reason, then ENTER" : v.mode === "model" ? "Write a part of the name" : v.mode === "folder" ? "" : v.asks ? "It waits for you" : v.ai.state === "works" ? "It works. You can already write the next message." : "Write to it" }
        }
    }
    Word { visible: v.ai.note !== ""; x: 48; y: foot.y - height - 6; width: v.rx - 76; wrapMode: Text.Wrap; size: 26; text: v.ai.note; color: Look.warn }

    // ---- choose a model ----
    Rectangle {
        visible: v.mode === "model"; x: 1; y: 68; width: v.rx - 2; height: foot.y - 68; color: Look.bg
        ListView {
            id: pickList
            x: 48; y: 12; width: parent.width - 76; height: parent.height - 24; clip: true; model: v.picks; currentIndex: v.pick; highlightMoveDuration: 0; boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                id: p
                required property var modelData
                required property int index
                width: ListView.view.width; height: 40
                Rectangle { visible: p.index === v.pick; anchors.fill: parent; color: Look.line }
                Word { x: 14; base: 29; width: 280; elide: Text.ElideRight; size: 25; text: p.modelData.partner; color: p.index === v.pick ? Look.bg : Look.line }
                Mono { x: 310; base: 28; width: parent.width - 460; elide: Text.ElideRight; size: 21; text: p.modelData.name; color: p.index === v.pick ? Look.bg : Look.ink }
                Mono { x: parent.width - width - 14; base: 28; size: 19; text: p.modelData.size ? Math.round(p.modelData.size / 1000) + " K" : ""; color: p.index === v.pick ? Look.bg : Look.line }
                MouseArea { anchors.fill: parent; onClicked: { v.pick = p.index; v.send() } }
            }
        }
        Word { visible: !v.picks.length; x: 48; y: 24; size: 28; text: v.ai.models.length ? "No model has this name." : "Your providers send their lists."; color: Look.line }
    }

    // ---- the question ----
    Rectangle {
        id: band
        readonly property var q: v.ai.ask || last
        property var last: ({ text: "", title: "", note: "", rows: [], always: false })
        property bool ready: false                    // a key that you still typed into your text must not answer
        readonly property bool whole: scroll.contentHeight <= scroll.height + 2 || end      // you have seen the end of it
        property bool end: false
        readonly property real tall: Math.min(v.height - 90, 232 + Math.min(scroll.contentHeight, v.height * 0.5))
        property real k: v.ai.ask ? 1 : 0
        Behavior on k { enabled: Look.motion; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        x: 1; width: v.rx - 2; height: tall * k; y: v.height - (v.wide ? 0 : 50) - 72 - height; visible: k > 0; clip: true; color: Qt.tint(Look.bg, Qt.alpha(Look.alert, 0.09))
        Timer { id: still; interval: 900; onTriggered: band.ready = true }
        Connections { target: v.ai; function onAskChanged() { if (v.ai.ask) { band.last = v.ai.ask; band.ready = false; band.end = false; scroll.contentY = 0; still.restart() } else still.stop() } }
        Component.onCompleted: if (v.ai.ask) { last = v.ai.ask; still.restart() }
        function move(d) { scroll.contentY = Math.max(0, Math.min(scroll.contentHeight - scroll.height, scroll.contentY + d)); if (scroll.contentY >= scroll.contentHeight - scroll.height - 2) end = true }
        function key(e) {
            const k = e.key;
            if (!ready) { still.restart(); return }
            if (e.isAutoRepeat && k !== Qt.Key_Down && k !== Qt.Key_Up) return;
            if (k === Qt.Key_Down) move(80); else if (k === Qt.Key_Up) move(-80);
            else if (k === Qt.Key_Escape) v.ai.answer("no");
            else if (k === Qt.Key_Tab) { v.kept = input.text; v.set("why") }
            else if (!whole) return;
            else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && e.modifiers === Qt.NoModifier) v.ai.answer("once");
            else if (k === Qt.Key_A && e.modifiers === Qt.NoModifier && q.always) v.ai.answer("always");
        }
        Rule { width: parent.width; height: 3; color: Look.alert } Rule { y: parent.height - 3; width: parent.width; height: 3; color: Look.alert }
        Title { id: big; visible: v.rx > 820; x: 47; base: 134; size: 112; text: Look.tr("承認"); color: Look.alert }
        readonly property real at: big.visible ? 320 : 47
        Mono { x: band.at; base: 46; size: 21; font.letterSpacing: 2; text: band.q.title; color: Look.alert }
        Flickable {
            id: scroll
            x: band.at; y: 62; width: band.width - x - 28; height: band.tall - 62 - 156; contentHeight: what.height; clip: true; interactive: contentHeight > height; boundsBehavior: Flickable.StopAtBounds
            onContentYChanged: if (contentY >= contentHeight - height - 2) band.end = true
            Column {
                id: what
                width: scroll.width; spacing: 8
                Mono { width: parent.width; wrapMode: Text.WrapAnywhere; size: band.q.text.length > 120 ? 22 : 29; font.weight: Font.DemiBold; text: band.q.text; color: Look.ink }
                Repeater { model: band.q.rows; Mono { required property string modelData; width: what.width; wrapMode: Text.WrapAnywhere; size: 20; text: modelData[0] + "   " + modelData.slice(1); color: modelData[0] === "+" ? Look.ok : modelData[0] === "-" ? Look.bad : Qt.alpha(Look.ink, 0.6) } }
            }
        }
        Word { x: band.at; y: band.tall - 146; width: band.width - x - 28; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; size: 25; font.weight: Font.Medium; text: band.whole ? band.q.note : "This is longer. The key ↓ shows the rest, then you can answer."; color: band.whole ? Look.ink : Look.warn }
        Row {
            x: band.at; y: band.tall - 62; spacing: 28; opacity: band.ready ? 1 : 0.35
            Key { cap: 0; press: "ENTER"; word: "Allow once"; off: !band.whole; onClicked: if (band.ready && band.whole) v.ai.answer("once") }
            Key { cap: 0; press: "A"; word: "Always in this talk"; visible: band.q.always; off: !band.whole; onClicked: if (band.ready && band.whole) v.ai.answer("always") }
            Key { cap: 0; press: "ESC"; word: "Refuse"; onClicked: v.ai.answer("no") }
            Key { cap: 0; press: "TAB"; word: "Say why"; visible: band.width > 1000; onClicked: { v.kept = input.text; v.set("why") } }
        }
    }

    Side { visible: v.wide; x: v.rx + 34; width: v.width - x - 28; height: v.height; ai: v.ai; app: v.app; empty: v.empty }
    Row { visible: !v.wide; x: 48; y: v.height - 46; spacing: 22; Hints { ai: v.ai; app: v.app; empty: v.empty; most: v.width - 90 } }
}
