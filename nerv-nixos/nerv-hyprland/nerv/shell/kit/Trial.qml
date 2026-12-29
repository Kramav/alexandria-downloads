import QtQuick
import Quickshell
import qs.kit
import "Debate.js" as Debate
// One password trial, for the lock and the login. It holds the clock and the answer, and draws nothing:
// the page only watches it, so a fault in a drawing can never keep a person out or let one in.
Scope {
    id: t
    property string mode: "rest"          // rest, think, yes, no
    property int tries: 0                 // wrong passwords so far
    property var past: []                 // the times of those wrong passwords
    property var reel: []                 // what the MAGI read out: [[block, text], ...]; block 0 BALTHASAR, 1 CASPER, 2 MELCHIOR
    property var order: [2, 0, 1]         // who answers first
    // From Enter to the desktop: 7.5, 4.5 or 2.5 seconds. Everything gets quicker together.
    // Each wrong try makes the debate 2 seconds longer, 12 at most. nerv-ctl motion off: no waiting at all.
    property int total: 7500
    readonly property real pace: total >= 7000 ? 1 : total >= 4000 ? 0.7 : 0.42
    readonly property int need: Look.motion ? Math.min(total - whole + 2000 * tries, 12000) : 1
    readonly property int verdict: 1800 * pace   // the three blocks answer one by one
    readonly property int whole: 3500 * pace     // then the band, and the way to the wall
    signal refused()
    signal opened()

    property double asked: 0
    property bool answered: false
    property bool good: false

    // "facts" is what the MAGI know now, see Debate.js.
    function ask(facts, time) {
        total = time;
        rest.stop();
        asked = Date.now(); answered = false; good = false;
        // A fault in the talk must never stop the check of the password.
        try {
            const d = Debate.argue(Object.assign({ tries: tries, past: past, room: Math.max(8, Math.floor(need / 115)) }, facts));
            reel = d.reel; order = d.order;
        } catch (e) { reel = []; order = [2, 0, 1] }
        mode = "think";
    }
    // The real answer. It waits here until the debate is over.
    function answer(ok) {
        if (mode !== "think" || answered) return;
        answered = true; good = ok;
        wait.interval = Math.max(1, need - (Date.now() - asked)); wait.restart();
    }
    function retype() { if (mode === "no") { rest.stop(); mode = "rest" } }
    function forget() { tries = 0; past = [] }

    Timer {
        id: wait
        onTriggered: {
            // A refusal starts with the block that knows the password.
            if (!t.good) t.order = [2, 1, 0];
            if (t.good) { t.mode = "yes"; open.start(); return }
            t.tries++; t.past = t.past.concat([t.asked]);
            t.mode = "no"; rest.restart(); t.refused();
        }
    }
    Timer { id: rest; interval: Look.motion ? t.verdict + 2200 : 2500; onTriggered: if (t.mode === "no") t.mode = "rest" }
    Timer { id: open; interval: Look.motion ? t.whole : 1; onTriggered: t.opened() }
}
