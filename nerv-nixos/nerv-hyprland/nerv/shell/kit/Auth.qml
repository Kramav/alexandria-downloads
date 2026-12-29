import QtQuick
import qs.kit
import "Geo.js" as Geo
// The password screen, used by both the login and the lock.
// It only draws. The real check is done by PAM in lock.qml and by greetd in greeter.qml.
FocusScope {
    id: a
    property string title: "LOCKED"
    property string file: "LOCK_SYS"
    property string who: ""
    property string hint: ""
    property string note: ""              // a message from the password check
    property string mode: "rest"          // rest, think, yes, no
    property int tries: 0                 // wrong passwords so far
    property var reel: []                 // what the MAGI read out while they think, from Trial.qml
    property int need: 1                  // how long they think, how long the verdict takes, and the whole way out, in ms
    property int verdict: 1
    property int whole: 1
    property real pace: 1
    property var order: [2, 0, 1]         // who answers first
    property alias text: input.text
    signal submit(string secret)
    signal retype()                       // typing again after a refusal; the owner of "mode" goes back to rest
    signal key(int code)
    readonly property color tint: mode === "rest" ? Look.line : !settled ? Look.num : mode === "yes" ? Look.ok : Look.bad
    readonly property color block: mode === "yes" ? Look.area : Look.alert
    readonly property bool tall: height > width
    // One clock for all motion: milliseconds since the mode changed. A slow computer drops pictures, but never takes longer.
    property double since: 0
    property real now: 0
    onModeChanged: { since = Date.now(); now = 0 }
    Timer {
        running: Look.motion && (a.mode === "think" ? a.now < a.need : a.mode === "yes" || a.mode === "no" && !a.settled)
        interval: a.mode === "think" ? 50 : 33; repeat: true
        onTriggered: a.now = Date.now() - a.since
    }
    readonly property real t: Look.motion ? now : 1e9
    // Nothing shows the answer before the last of the three blocks has given it.
    readonly property bool settled: (mode === "yes" || mode === "no") && t >= verdict
    function part(from, to) { return Math.max(0, Math.min(1, (t - from) / (to - from))) }
    function ease(x) { return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(2 - 2 * x, 3) / 2 }
    // At the end, the MAGI glide to their place on the wall while the rest fades.
    readonly property real glide: mode === "yes" ? ease(part(whole - 900 * pace, whole - 50 * pace)) : 0
    // The MAGI sleep until the first letter. It happens once, and does not follow the letters.
    property real stir: input.text.length ? 1 : 0
    Behavior on stir { enabled: Look.motion; NumberAnimation { duration: 300 } }
    // The green line between two blocks runs from the one that answered first to the other. Below 0: against the drawing.
    function link(from, to) {
        const f = order.indexOf(from), g = order.indexOf(to), late = Math.max(f, g), start = Math.abs(f - g) === 2 ? 1500 : late * 550 - 150;
        return part(start * pace, (start + 300) * pace) * (f < g ? 1 : -1);
    }
    // The three blocks while they think and while they answer.
    function blocks() {
        if (mode === "rest") { const c = Qt.alpha(Look.line, 0.45 + 0.55 * stir); return [0, 1, 2].map(i => ({ text: "OFFLINE", ink: c, edge: c })) }
        if (mode === "think") {
            if (!Look.motion || !reel.length) return [0, 1, 2].map(i => ({ text: Look.tr("審議中"), kanji: true, ink: Look.num, edge: Look.num }));
            const k = Math.min(reel.length - 1, Math.floor(now / (need / reel.length)));
            return [0, 1, 2].map(i => {
                const speaks = reel[k][0] === i;
                return { lines: reel.slice(0, k + 1).filter(l => l[0] === i).map(l => l[1]).slice(-3), ink: speaks ? Look.num : Look.line, edge: speaks ? Look.num : Look.line, dim: !speaks };
            });
        }
        return [0, 1, 2].map(i => {
            const turn = order.indexOf(i), rise = ease(part(turn * 550 * pace, (turn * 550 + 500) * pace));
            return { text: mode === "yes" ? Look.tr("承認") : Look.tr("否決"), under: Look.tr("審議中"), kanji: true, ink: Look.num, fill: mode === "yes" ? Look.area : Look.alert,
                     edge: rise < 1 ? Look.num : mode === "yes" ? Look.line : Look.alert, rise: rise, fade: 1 - part(whole - 900 * pace, whole - 600 * pace) * (mode === "yes" ? 1 : 0) };
        });
    }
    // The known numbers of the web: 423 Locked, 401 Unauthorized, 200 OK. While checking there is no number yet.
    readonly property string shown: mode === "rest" || settled ? mode : "think"
    readonly property int wrong: mode === "no" && !settled ? tries - 1 : tries
    property int held: 0                  // letters on the screen while the MAGI deliberate
    readonly property var codes: ({ rest: ["423", "LOCKED", "6"], think: ["", "CHECKING", "6"], no: ["401", "UNAUTHORIZED", "4"], yes: ["200", "OK", "6"] })
    property alias caps: board.caps
    property alias layout: board.layout
    Keyboard { id: board }
    focus: true

    Backdrop { anchors.fill: parent }
    Stripes { opacity: 1 - a.glide; width: parent.width; height: 26 * page.scale; color: a.tint }
    Stripes { opacity: 1 - a.glide; width: parent.width; height: 26 * page.scale; anchors.bottom: parent.bottom; color: a.tint }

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

    Item {
        id: page
        width: a.tall ? 1080 : 1920; height: a.tall ? 1920 : 1080
        anchors.centerIn: parent
        scale: Math.min(a.width / width, a.height / height)
        Item {
            opacity: 1 - a.glide
            Title { x: 110; base: 130; size: 64; text: a.title; color: a.tint }
            Logo { x: 690; y: 76; width: 250; height: 250; color: a.tint }
            Clock { x: 110; y: 166; width: 560; height: 190; exact: true; color: a.mode === "no" && a.settled ? Look.bad : Look.num }
            Code {
                x: 110; y: 392; tint: a.tint; type: false; number: a.codes[a.shown][0]
                rows: [["FILE", a.file], ["EXTENSION", a.wrong + (a.wrong === 1 ? " WRONG TRY" : " WRONG TRIES")], ["EX_MODE", a.codes[a.shown][1]], ["PRIORITY", a.codes[a.shown][2]]]
            }
            Poly { points: Geo.cut(110, 660, 690, 92, 14); stroke: a.tint; line: 3; fill: Qt.alpha(Look.bg, 0.6) }
            Repeater {
                model: Math.min(11, a.shown === "think" ? a.held : input.text.length)
                Cell { required property int index; r: 20; x: 143 + index * 58; y: 686; mode: a.shown === "no" ? "bad" : a.shown === "yes" ? "ok" : "busy" }
            }
            Word {
                x: 110; base: 796; width: 800; elide: Text.ElideRight; size: 32; color: a.tint; font.letterSpacing: 3
                text: a.shown === "think" ? "THE MAGI DELIBERATE" : a.note !== "" ? a.note.toUpperCase() : a.shown === "yes" ? "WELCOME BACK" : a.shown === "no" ? "WRONG PASSWORD" : "PASSWORD OF " + a.who.toUpperCase()
            }
            Word {
                x: 110; base: 836; width: 690; elide: Text.ElideRight; size: a.caps ? 32 : 24; opacity: a.caps ? 1 : 0.7; font.letterSpacing: a.caps ? 3 : 1
                color: a.caps ? Look.warn : Look.line
                text: a.caps ? "CAPS LOCK IS ON" : a.layout ? "KEYBOARD: " + a.layout.toUpperCase() : ""
            }
            Word { x: 110; base: a.tall ? 886 : 1036; size: 24; opacity: 0.7; text: a.hint }
        }
        Magi {
            readonly property real fromX: a.tall ? 540 : 1370
            readonly property real fromY: a.tall ? 1230 : 470
            scale: 0.95; transformOrigin: Item.TopLeft
            x: fromX + ((a.tall ? 540 : 960) - fromX) * a.glide - 435 * scale      // the end is the place in Wall.qml
            y: fromY + ((a.tall ? 790 : 455) - fromY) * a.glide - 332 * scale
            blocks: a.blocks()
            live: false                // the clock above moves everything
            link: a.mode === "yes" ? [a.link(2, 0), a.link(0, 1), a.link(1, 2)] : [0, 0, 0]
        }
    }
    Rectangle {
        visible: a.settled
        opacity: 1 - a.glide
        width: parent.width; height: 150 * page.scale; y: page.y + page.height / 2 + ((a.tall ? 1660 : 850) - page.height / 2) * page.scale; color: a.block
        Row {
            anchors.centerIn: parent; scale: page.scale * (a.tall ? 0.8 : 1); spacing: 70
            Title { size: 104; color: Look.bg; text: a.mode === "yes" ? Look.tr("承認") : Look.tr("否決"); anchors.verticalCenter: parent.verticalCenter }
            Word { size: 80; font.letterSpacing: 5; font.weight: Font.Bold; color: Look.bg; text: a.mode === "yes" ? "ACCESS GRANTED" : "ACCESS DENIED"; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Crt { anchors.fill: parent }
}
