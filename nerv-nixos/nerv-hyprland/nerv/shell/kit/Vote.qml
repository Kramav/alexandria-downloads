import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
// The power vote. nerv-vote does the real checks; this page shows them and waits for your answer.
//   MELCHIOR: does heavy work run?  BALTHASAR: is data still being written?  CASPER: did a program ask to wait?
FocusScope {
    id: v
    property string kind: "off"               // off, restart, sleep
    signal closed()
    property var head: ({ code: "", file: "", drive: "" })
    property var why: [undefined, undefined, undefined]      // "" = agrees, text = the reason against
    property var write: null                  // left, total, about, stuck, drive
    property int total: 0
    property var safe: []
    property var busy: []
    property bool skip: false                 // Enter: no show
    property var passed: []                   // blocks whose refusal you overruled, one hold of Enter for each
    readonly property bool anyway: passed.length > 0
    property real held: 0                     // 0 to 1: how long Enter is down after a refusal
    readonly property int hold: 1000          // so long it must stay down
    property bool force: false                // Enter while a drive is stuck
    property string stage: "vote"             // vote, release, stop, gone
    property real t: 0
    readonly property var at: [2.6, 3.4, 1.6]       // seconds until each block answers
    readonly property var shown: why.map((w, i) => i === 0 && force || w !== undefined && (skip || !Look.motion || t >= at[i]))
    readonly property int refuses: { const i = [2, 1].find(i => shown[i] && why[i] && passed.indexOf(i) < 0); return i === undefined ? -1 : i }
    readonly property string against: refuses < 0 ? "" : why[refuses]
    readonly property bool decided: shown[0] && shown[1] && shown[2] && !against
    readonly property bool stuck: write !== null && why[0] === undefined && !force && write.stuck > 0
    readonly property string verb: ({ off: "Power off", restart: "Restart", sleep: "Sleep" })[kind] || ""
    focus: true

    function state() { return { kind: kind, stage: stage, why: why, against: against, held: held, write: write, wrote: why[0] === "", safe: safe } }
    function end() { asking.running = false; stage = "gone"; closed() }
    function proceed() {
        if (stage !== "vote") return;
        stage = "release";
        if (kind === "sleep" || force) stop(); else freeing.running = true;
    }
    function stop() { stage = "stop"; if (skip || anyway || kind === "sleep") act.start(); else pause.start() }
    onDecidedChanged: if (decided) { if (skip || anyway || !Look.motion) proceed(); else calm.start() }
    Timer { id: calm; interval: 1200; onTriggered: v.proceed() }
    Timer { id: pause; interval: 3000; onTriggered: act.start() }
    Timer { id: act; interval: 60; onTriggered: { Quickshell.execDetached(["nerv-power", "now", v.kind]); if (v.kind === "sleep") v.end(); else late.start() } }
    Timer { id: late; interval: 20000; onTriggered: v.end() }        // the computer did not stop: give the desktop back
    Timer { interval: 100; repeat: true; running: v.stage === "vote" && v.t < 4; onTriggered: v.t += 0.1 }
    // When each block began to show its answer, for the motion of the filling.
    property var since: [0, 0, 0]
    property double now: 0
    onShownChanged: { const s = since.slice(); for (let i = 0; i < 3; i++) if (shown[i] && !s[i]) s[i] = Date.now(); since = s; now = Date.now() }
    Timer { interval: 50; repeat: true; running: Look.motion && v.since.some(t => t && v.now - t < 800); onTriggered: v.now = Date.now() }
    function filled(i) { return !Look.motion ? 1 : Math.max(0, Math.min(1, (now - since[i]) / 600)) }

    Process {
        id: asking
        command: ["nerv-vote", "check", v.kind]; running: true
        stdout: SplitParser {
            onRead: line => {
                let d; try { d = JSON.parse(line) } catch (e) { return }
                const set = (i, text) => { const w = v.why.slice(); w[i] = text; v.why = w };
                if (d.code !== undefined) v.head = d;
                else if (d.block !== undefined) set(d.block === 2 ? 2 : 1, d.why);
                else if (d.write) { v.write = d.write; v.total = d.write.total }
                else if (d.written !== undefined) set(0, "");
            }
        }
        // If the check program breaks, the computer must still be able to stop. The page then does not say "all written".
        onExited: if (v.why.indexOf(undefined) >= 0) { if (v.why[0] === undefined) v.force = true; v.why = [v.why[0], v.why[1] || "", v.why[2] || ""] }
    }
    Process {
        id: freeing
        command: ["nerv-vote", "release"]
        stdout: SplitParser { onRead: line => { try { const d = JSON.parse(line); v.safe = d.safe; v.busy = d.busy } catch (e) {} } }
        onExited: if (v.safe.length && !v.skip) told.start(); else v.stop()
    }
    Timer { id: told; interval: 1800; onTriggered: v.stop() }

    // "Anyway" needs a new press of Enter that stays down. A quick press, or one that began before the refusal, does nothing.
    function release() { holding.stop(); held = 0 }
    onAgainstChanged: release()
    onStuckChanged: release()
    onActiveFocusChanged: if (!activeFocus) release()
    Timer {
        id: holding; interval: 50; repeat: true
        onTriggered: {
            v.held = Math.min(1, v.held + interval / v.hold);
            if (v.held < 1) return;
            stop();
            if (v.refuses >= 0) v.passed = v.passed.concat([v.refuses]); else if (v.stuck) v.force = true;
            v.release();
        }
    }
    Keys.onReleased: e => { if (!e.isAutoRepeat && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) release() }
    Keys.onPressed: e => {
        e.accepted = true;
        if (e.isAutoRepeat) return;
        if (e.key === Qt.Key_Escape && stage !== "gone" && !late.running) { calm.stop(); pause.stop(); act.stop(); told.stop(); end() }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            if (stage === "stop") { if (pause.running) { pause.stop(); act.start() } }
            else if (against || stuck) { held = 0; holding.start() }
            else { skip = true; if (decided && calm.running) { calm.stop(); proceed() } }
        }
    }
    MouseArea { anchors.fill: parent; onPressed: v.forceActiveFocus() }
    Component.onCompleted: forceActiveFocus()

    Rectangle { anchors.fill: parent; color: Look.bg }
    Page {
        id: page
        anchors.fill: parent
        readonly property bool writing: v.shown[0] === false && v.t >= 2 && v.write !== null && v.why[0] === undefined
        readonly property bool ends: v.stage === "stop" || v.stage === "gone"
        readonly property real part: v.why[0] === "" || !v.total ? 1 : Math.max(0, 1 - v.write.left / v.total)
        Title { x: 20; base: page.head + 62; size: v.kind === "restart" && page.ends ? 80 : 104; text: Look.tr(!page.ends ? "提訴" : v.kind === "restart" ? "再起動" : "停止") }
        Title { x: 300; base: page.head + 58; size: 60; text: page.ends && v.total >= 20 && v.kind !== "sleep" ? "FINAL WRITE" : v.verb.toUpperCase() }
        Mono {
            x: 300; base: page.head + 130; width: 780; elide: Text.ElideRight; color: Look.num; visible: !page.ends
            text: v.safe.length ? "ALL WRITTEN. " + v.safe.join(" AND ").toUpperCase() + (v.safe.length > 1 ? " ARE" : " IS") + " SAFE TO REMOVE" : page.writing ? v.write.drive.toUpperCase() : "THE MAGI DECIDE"
        }
        Mono { x: 300; base: page.head + 166; opacity: 0.85; visible: !page.ends; text: page.writing ? v.write.left + " OF " + v.total + " MB LEFT" : "CODE " + (v.head.code || "") + "   USER   NOW" }
        // What is still being written, always in view until the last megabyte.
        Item {
            visible: !page.ends && !v.against && (page.writing || v.safe.length > 0 || v.decided && !v.force && v.total >= 20)
            y: page.head + 200
            Rectangle { width: 790; height: 14; color: Look.line; opacity: 0.2 }
            Rectangle { width: 790 * page.part; height: 14; color: page.part === 1 ? Look.ok : Look.num }
        }
        Mono {
            visible: !page.ends && !v.against && !v.stuck; x: 300; base: page.head + 250; opacity: 0.85
            text: page.writing || v.stage !== "vote" ? "ESC  cancel" : "ENTER  skip     ESC  cancel"
        }
        Clock { x: page.wide - 22; y: page.head + 44; seconds: Look.motion; visible: !page.ends }
        Magi {
            x: page.cx; y: page.cy; k: page.k; visible: !page.ends
            title: v.decided ? Look.tr("決議") : "MAGI"; tint: v.against ? Look.alert : Look.line
            blocks: [0, 1, 2].map(i => {
                if (i === 0 && page.writing) return { lines: [v.write.left + " MB LEFT", v.write.stuck ? "NO MOVE FOR " + v.write.stuck + " S" : v.write.about ? "ABOUT " + v.write.about + " S" : "MEASURING"], base: Look.num, strong: true, u: page.part, rim: Look.num, edge: 0.9 };
                if (!v.shown[i]) return { word: Look.tr("審議中"), tint: Look.num, base: Look.num, rim: Look.line, edge: 0.9 };
                const no = v.why[i] && v.passed.indexOf(i) < 0, c = no ? Look.alert : Look.ok;
                return { word: Look.tr(no ? "否決" : "承認"), tint: Look.ink, base: c, strong: true, u: v.filled(i), rim: c, edge: 0.9 };
            })
        }
        Item {      // a no, or a drive that does not answer
            visible: v.stage === "vote" && (v.against !== "" || v.stuck)
            y: page.high - 150; width: page.wide; height: 150
            Rectangle { anchors.fill: parent; color: Look.bg }
            Rectangle { width: parent.width; height: 26; color: Look.alert }
            Rectangle { y: 26; width: parent.width * v.held; height: 8; color: Look.num }
            Rectangle { y: 148; width: parent.width; height: 2; color: Look.alert }
            Title { x: 20; base: 118; size: 88; text: Look.tr("否決"); color: Look.alert }
            Word { x: 250; base: 100; size: 56; width: Math.max(200, page.tall ? page.wide - 280 : hold.x - 290); fontSizeMode: Text.HorizontalFit; minimumPixelSize: 24; elide: Text.ElideRight; color: Look.ink; text: v.against ? v.against.toUpperCase() : "THE DRIVE DOES NOT ANSWER" }
            Row {
                id: hold
                x: page.wide - 24 - width; y: page.tall ? 108 : 72; spacing: 40
                Key { cap: 0; press: "HOLD ENTER"; word: v.verb + " anyway" }
                Key { cap: 0; press: "ESC"; word: "Go back" }
            }
        }
        Crt { width: page.wide; height: page.high }
    }
}
