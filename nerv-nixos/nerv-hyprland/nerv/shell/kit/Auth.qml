import QtQuick
import Quickshell.Io
import qs.kit
import "Geo.js" as Geo
// The password screen, used by both the login and the lock. The MAGI, the clock and the lines stand where the wall has them.
// It only draws. The real check is done by PAM in lock.qml and by greetd in greeter.qml.
FocusScope {
    id: a
    property bool login: false
    property string who: ""
    property string note: ""              // a message from the password check
    property string mode: "rest"          // rest, think, yes, no
    property int tries: 0                 // wrong passwords so far
    property var past: []
    property var took: []
    property var reel: []                 // what the MAGI read out while they think, from Trial.qml
    property var scene: ({ who: -1, turn: false, lines: [], flips: [], end: 1.8 })
    property int need: 1                  // how long they think, how long the verdict takes, and the whole way out, in ms
    property int verdict: 1
    property int whole: 1
    property real pace: 1
    property var hints: []
    property alias text: input.text
    signal submit(string secret)
    signal retype()                       // typing again after a refusal; the owner of "mode" goes back to rest
    signal key(int code)
    // One clock for all motion: milliseconds since the mode changed. A slow computer drops pictures, but never takes longer.
    property double since: 0
    property real now: 0
    onModeChanged: { since = Date.now(); now = 0 }
    Timer {
        running: Look.motion && (a.mode === "think" ? true : a.mode === "yes" || a.mode === "no" && a.now < a.verdict + 700)
        interval: 50; repeat: true
        onTriggered: a.now = Date.now() - a.since
    }
    readonly property real t: Look.motion ? now : 1e9
    // Nothing shows the answer before the last of the three blocks has given it.
    readonly property bool settled: (mode === "yes" || mode === "no") && t >= verdict
    readonly property bool deciding: (mode === "yes" || mode === "no") && !settled
    readonly property bool good: mode === "yes"
    function soft(x) { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x) }
    readonly property real leave: mode === "yes" && Look.motion ? soft((t - whole + 700 * pace) / (600 * pace)) : 0
    readonly property var names: ["BALTHASAR", "CASPER", "MELCHIOR"]
    readonly property var at: scene.who < 0 ? [0.6 * pace, 1.2 * pace, 0] : scene.turn ? [0, 0.6, 1.2] : [0.6, 1.2, 0]      // seconds until each block votes
    // When block i changes its answer, in seconds. Never: 1e9.
    function flip(i) { return scene.who < 0 ? 1e9 : scene.turn ? (i === scene.who ? 1e9 : scene.flips[i === 0 ? 0 : 1]) : i === scene.who ? scene.flips[0] : 1e9 }
    // "2 : 1" while they do not agree.
    readonly property string title: {
        if (settled) return "3 : 0";
        if (!deciding || scene.who < 0 || t / 1000 < 1.9) return "MAGI";
        const changed = [0, 1, 2].filter(i => t / 1000 >= flip(i) + 1.4).length;
        return scene.turn ? (changed ? "2 : 1" : "1 : 2") : "2 : 1";
    }
    readonly property color verdictColor: good ? Look.ok : Look.bad
    function blocks() {
        if (mode === "rest") return [0, 1, 2].map(() => ({ word: Look.tr("待機"), tint: Look.line, base: Look.line }));
        if (mode === "think") {
            const n = Look.motion && reel.length ? Math.min(reel.length, 1 + Math.floor(now / (need / reel.length))) : 0;
            return [0, 1, 2].map(i => {
                const mine = reel.slice(0, n).filter(l => l[0] === i).map(l => l[1]), speaks = n && reel[n - 1][0] === i;
                return { word: Look.tr("審議中"), lines: mine, tint: Look.num, base: Look.num, edge: speaks ? 0.95 : 0.5, rim: speaks ? Look.num : Look.line, lift: speaks ? 0.6 : 0 };
            });
        }
        const e = t / 1000, F = verdictColor, D = good ? Look.bad : Look.ok;
        return [0, 1, 2].map(i => {
            if (e < at[i]) return { word: Look.tr("審議中"), tint: Look.num, base: Look.num, edge: 0.8 };
            const against = scene.who >= 0 && (scene.turn ? i !== scene.who : i === scene.who), color = against ? D : F, u = soft((e - at[i]) / (scene.who < 0 ? 0.6 * pace : 0.6));
            const mine = settled ? [] : scene.lines.filter(l => l[1] === i && l[0] <= e).slice(-2).map(l => l[2]), changed = e >= flip(i);
            const said = against && !settled && !mine.length ? [good ? "I SAY NO" : "I SAY YES"] : mine;
            const word = against && !changed ? !good : good;
            return { word: Look.tr(word ? "承認" : "否決"), tint: Look.ink, lines: said, base: color, strong: true, u: settled ? 1 : u, flood: F, wash: changed ? (e - flip(i)) / 1.4 : 0, edge: 0.9, rim: settled || !against ? F : D };
        });
    }
    // The arguments run as lines between the blocks.
    readonly property var links: !deciding || scene.who < 0 ? [] : scene.lines.filter(l => l[1] !== l[3] && l[0] <= t / 1000).map(l =>
        [l[1], l[3], soft((t / 1000 - l[0]) / 0.5), 1 - soft((t / 1000 - (scene.turn ? flip(l[3]) : scene.flips[0]) - 1.2) / 0.4), "" + verdictColor, true])
    readonly property string says: {
        if (mode === "think" || deciding && scene.who < 0) return "THE MAGI DELIBERATE";
        if (deciding) {
            const e = t / 1000, next = [0, 1, 2].filter(i => flip(i) <= e).pop();
            return e < 1.9 ? "THE MAGI DELIBERATE" : next === undefined ? names[scene.who] + (scene.turn ? " STANDS ALONE" : " DISAGREES") : names[next] + " CHANGES ITS ANSWER";
        }
        return note !== "" ? note.toUpperCase() : mode === "yes" ? "WELCOME BACK" : mode === "no" ? "WRONG PASSWORD" : "ENTER YOUR PASSWORD";
    }
    property int held: 0                  // letters on the screen while the MAGI deliberate
    property alias caps: board.caps
    property alias layout: board.layout
    Keyboard { id: board }
    FileView { id: host; path: "/proc/sys/kernel/hostname"; blockLoading: true }
    focus: true
    Rectangle { anchors.fill: parent; color: Look.bg }

    TextInput {
        id: input
        focus: true; opacity: 0; width: 1; height: 1
        echoMode: TextInput.Password; maximumLength: 512
        readOnly: a.mode === "think" || a.mode === "yes"
        onTextEdited: if (a.mode === "no") a.retype()        // never set mode here: that would cut the binding
        onAccepted: if (!readOnly && text.length) { a.held = text.length; a.submit(text) }
        Keys.onReleased: board.ask()
        Keys.onPressed: e => {
            board.ask();
            if (e.key === Qt.Key_Escape) { text = ""; e.accepted = true }
            else if (e.key >= Qt.Key_F1 && e.key <= Qt.Key_F12 || e.key === Qt.Key_Tab) { a.key(e.key); e.accepted = true }
        }
    }
    MouseArea { anchors.fill: parent; onPressed: input.forceActiveFocus() }

    Page {
        id: page
        anchors.fill: parent
        readonly property color tint: a.settled ? a.verdictColor : Look.num
        Item {      // the left column leaves, and the lists of the wall come to its place
            opacity: 1 - a.leave
            Logo { visible: a.login; x: 58; y: page.roof + 22; width: 124; height: 124; color: Look.line }
            Title { x: 300; base: page.head + (a.login ? 40 : 58); size: 60; text: a.login ? "NERV" : a.good && a.settled ? "UNLOCKED" : "LOCKED"; color: a.settled ? a.verdictColor : Look.num }
            Mono { visible: a.login; x: 300; base: page.head + 82; text: a.who.toUpperCase(); color: Look.ink }
            Rule { y: page.field; width: 790 }
            Rule { y: page.field + 76; width: 790 }
            Repeater {
                model: Math.min(10, a.mode === "think" || a.deciding ? a.held : a.mode === "yes" ? a.held : input.text.length)
                Poly { required property int index; points: Geo.hex(318 + index * 46, page.field + 38, 17); fill: a.settled && a.good ? Look.ok : Look.line }
            }
            Rectangle {
                id: cursor
                visible: (a.mode === "rest" || a.mode === "no" && a.settled) && blink.on
                x: 300 + Math.min(10, input.text.length) * 46; y: page.field + 20; width: 3; height: 36; color: Look.line
                Timer { id: blink; property bool on: true; interval: 600; repeat: true; running: Look.motion && a.mode !== "think"; onTriggered: on = !on }
            }
            Mono { x: 300; base: page.field + 122; width: 780; elide: Text.ElideRight; text: a.says; color: a.settled ? a.verdictColor : a.deciding && a.scene.who >= 0 ? Look.ink : Look.num }
            Mono {
                x: 300; base: page.field + 158; opacity: a.caps ? 1 : 0.85; color: a.caps ? Look.warn : Look.line
                text: a.caps ? "CAPS LOCK IS ON" : a.mode === "no" && a.settled ? "CODE 401   " + a.tries + (a.tries === 1 ? " WRONG TRY" : " WRONG TRIES") : a.layout ? "KEYBOARD: " + a.layout.toUpperCase() : ""
            }
            // Every wrong try, and how long its check took.
            Item {
                id: table
                visible: a.tries > 0
                y: page.field + 236
                readonly property int shown: a.deciding && a.mode === "no" ? a.past.length - 1 : a.past.length
                readonly property int first: Math.max(0, shown - 6)
                Mono { x: 300; base: 0; text: "TRY" }
                Mono { x: 660 - width; base: 0; text: "AT" }
                Mono { x: 790 - width; base: 0; text: "CHECK" }
                Rectangle { x: 276; y: 12; width: 1.2; height: 4 + lines.count * 38; color: Look.line; opacity: 0.55 }
                Repeater {
                    id: lines
                    model: table.shown - table.first + (a.mode === "think" ? 1 : 0)
                    Item {
                        required property int index
                        readonly property int at: table.first + index
                        readonly property bool runs: at >= table.shown
                        readonly property real sec: (runs ? Math.min(a.now, a.need) : a.took[at] || 0) / 1000
                        readonly property color tint: runs ? Look.num : Look.bad
                        y: 16 + index * 38
                        Rectangle { y: 4; height: 18; width: Math.max(3, 276 * parent.sec / 12); color: parent.tint; opacity: 0.85 }
                        Mono { x: 300; base: 22; text: parent.at + 1; color: parent.runs ? Look.num : Look.ink }
                        Mono { x: 660 - width; base: 22; text: Qt.formatTime(new Date(parent.runs ? a.since : a.past[parent.at] || 0), "HH:mm:ss"); color: parent.runs ? Look.num : Look.ink }
                        Mono { x: 790 - width; base: 22; text: parent.sec.toFixed(parent.runs ? 0 : 1) + " S"; color: parent.tint }
                    }
                }
            }
            Column {
                x: 300; y: page.high - 40 - height - (band.visible ? 130 : 0); spacing: 6
                Repeater { model: a.hints; Mono { required property string modelData; text: modelData; opacity: 0.85 } }
            }
        }
        Clock { x: page.wide - 22; y: page.head + 44; seconds: Look.motion; exact: true }
        Mono { x: page.wide - 24 - width; base: page.head + 80; text: host.text().trim().toUpperCase(); color: Look.ink; opacity: 0.85 }
        Magi { x: page.cx; y: page.cy; k: page.k; live: Look.motion; blocks: a.blocks(); links: a.links; title: a.title; tint: a.settled ? a.verdictColor : a.title !== "MAGI" ? Look.ink : Look.line }
        Item {
            id: band
            visible: a.mode === "no" && a.settled
            y: page.high - 150; width: page.wide; height: 150
            Rectangle { anchors.fill: parent; color: Look.bg }
            Rectangle { width: parent.width; height: 26; color: Look.bad }
            Rectangle { y: 148; width: parent.width; height: 2; color: Look.bad }
            Title { x: 20; base: 118; size: 88; text: Look.tr("否決"); color: Look.bad }
            Word { x: 300; base: 104; size: 60; font.letterSpacing: 1; text: "ACCESS DENIED"; color: Look.ink }
        }
        Crt { width: page.wide; height: page.high }
    }
}
