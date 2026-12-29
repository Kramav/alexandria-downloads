import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
import "Geo.js" as Geo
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
    readonly property var at: [2, 3, 1]       // seconds until each block answers
    readonly property var shown: why.map((w, i) => i === 0 && force || w !== undefined && (skip || !Look.motion || t >= at[i]))
    readonly property int refuses: { const i = [2, 1].find(i => shown[i] && why[i] && passed.indexOf(i) < 0); return i === undefined ? -1 : i }
    readonly property string against: refuses < 0 ? "" : why[refuses]
    readonly property bool decided: shown[0] && shown[1] && shown[2] && !against
    readonly property bool stuck: write !== null && why[0] === undefined && !force && write.stuck > 0
    readonly property string verb: ({ off: "Power off", restart: "Restart", sleep: "Sleep" })[kind] || ""
    readonly property bool tall: height > width
    readonly property color mark: against ? Look.alert : decided ? Look.ok : Look.num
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

    Backdrop { anchors.fill: parent }
    Item {
        id: page
        width: v.tall ? 1080 : 1920; height: v.tall ? 1920 : 1080
        anchors.centerIn: parent
        scale: Math.min(v.width / width, v.height / height)
        readonly property bool writing: v.shown[0] === false && v.t >= 2 && v.write !== null && v.why[0] === undefined
        Item {
            visible: v.stage === "vote" || v.stage === "release"
            anchors.fill: parent
            Repeater { model: [60, 232]; Rectangle { required property int modelData; x: -2000; width: 6000; y: modelData; height: 6; color: Look.area } }
            Title { text: Look.tr("提訴"); size: v.tall ? 110 : 132; font.letterSpacing: 30; mid: v.tall ? 270 : 315; base: 196 }
            Title { text: Look.tr("決議"); size: v.tall ? 110 : 132; font.letterSpacing: 30; mid: v.tall ? 825 : 1635; base: 196 }
            Code {
                x: 60; y: 300; number: v.head.code || ""; tint: Look.line
                rows: [["FILE", v.head.file || ""], ["EXTENSION", v.write ? v.write.drive : v.head.drive || ""], ["EX_MODE", "USER"], ["PRIORITY", "NOW"]]
            }
            Tag { x: v.tall ? 830 : 1520; y: 300; tint: v.mark; text: v.against ? Look.tr("否決") : v.decided ? Look.tr("承認") : page.writing ? Look.tr("書き込み中") : Look.tr("審議中") }
            Magi {
                scale: 0.95; transformOrigin: Item.TopLeft
                x: (v.tall ? 540 : 960) - 435 * scale; y: (v.tall ? 1000 : 480) - 332 * scale
                blocks: [0, 1, 2].map(i => {
                    if (i === 0 && page.writing) return { text: v.write.left + " MB LEFT", sub: v.write.stuck ? "NO PROGRESS FOR " + v.write.stuck + " s" : v.write.about ? "ABOUT " + v.write.about + " s" : "MEASURING", ink: Look.num };
                    if (!v.shown[i]) return { text: Look.tr("審議中"), kanji: true, ink: Look.num };
                    return v.why[i] && v.passed.indexOf(i) < 0 ? { text: Look.tr("否決"), kanji: true, fill: Look.alert, edge: Look.alert } : { text: Look.tr("承認"), kanji: true, fill: Look.area };
                })
            }
        }
        // What is still being written, always in view until the last megabyte.
        Item {
            id: bar
            visible: !v.against && v.stage !== "stop" && v.stage !== "gone" && (page.writing || v.safe.length > 0 || (v.decided && !v.force && v.total >= 20))
            x: (page.width - 900) / 2; y: v.tall ? 1480 : 830
            readonly property real part: v.why[0] === "" || !v.total ? 1 : Math.max(0, 1 - v.write.left / v.total)
            Poly { points: Geo.cut(0, 0, 900, 54, 14); stroke: Look.line; line: 2 }
            Rectangle { x: 14; y: 6; height: 42; width: 872 * bar.part; color: bar.part === 1 ? Look.area : Look.num }
            Word {
                mid: 450; base: 102; size: 32; color: Look.ink
                text: v.safe.length ? "ALL WRITTEN. " + v.safe.join(" AND ").toUpperCase() + (v.safe.length > 1 ? " ARE" : " IS") + " SAFE TO REMOVE."
                    : page.writing ? v.write.drive.toUpperCase() + "   " + v.write.left + " OF " + v.total + " MB LEFT" : "ALL WRITTEN."
            }
        }
        Item {
            visible: v.stage === "stop" || v.stage === "gone"
            anchors.fill: parent
            Title { text: v.kind === "restart" ? Look.tr("再起動") : Look.tr("停止"); size: 200; mid: page.width / 2; base: page.height / 2 - 20 }
            Word { text: v.total >= 20 && v.kind !== "sleep" ? "FINAL WRITE" : v.verb.toUpperCase(); size: 44; font.letterSpacing: 8; mid: page.width / 2; base: page.height / 2 + 80 }
        }
        Item {
            anchors.fill: parent
            visible: v.stage === "vote"
            Rectangle {
                visible: v.against !== ""
                x: -2000; width: 6000; y: v.tall ? 1440 : 800; height: 150; color: Look.alert
                Rectangle { width: page.width * v.held; x: 2000; y: 138; height: 12; color: Look.bg }
                Row {
                    anchors.centerIn: parent; anchors.horizontalCenterOffset: page.width / 2 - 1000; spacing: 50
                    scale: Math.min(1, (page.width - 80) / width)
                    Title { text: Look.tr("否決"); size: 96; color: Look.bg; anchors.verticalCenter: parent.verticalCenter }
                    Word { text: v.against.toUpperCase(); size: 74; font.weight: Font.Bold; font.letterSpacing: 5; color: Look.bg; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            Rectangle { x: keysNow.x; y: keysNow.y - 12; height: 6; width: keysNow.width * v.held; color: Look.alert }
            Hint {
                id: keysNow
                x: page.width - 34 - width; y: page.height - 68
                keys: v.against || v.stuck ? [["HOLD ENTER", v.verb + " anyway"], ["ESC", "Go back"]] : page.writing ? [["ESC", "Cancel"]] : [["ENTER", "Skip"], ["ESC", "Cancel"]]
            }
        }
    }
    Crt { anchors.fill: parent }
}
