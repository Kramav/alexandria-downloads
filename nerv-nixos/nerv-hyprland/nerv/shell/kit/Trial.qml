import QtQuick
import Quickshell
import qs.kit
// One password trial, for the lock and the login. It holds the clock and the answer, and draws nothing:
// the page only watches it, so a fault in a drawing can never keep a person out or let one in.
Scope {
    id: t
    property string mode: "rest"          // rest, think, yes, no
    property int tries: 0                 // wrong passwords so far
    property var past: []                 // the times of those wrong passwords
    property var reel: []                 // what the MAGI read out: [[block, text], ...]; block 0 BALTHASAR, 1 CASPER, 2 MELCHIOR
    // The debate: 4 seconds, and 2 more for each wrong try, 12 at most. nerv-ctl motion off: no waiting at all.
    readonly property int need: Look.motion ? Math.min(4000 + 2000 * tries, 12000) : 1
    readonly property int verdict: 1800   // the three blocks answer one by one
    readonly property int whole: 3500     // then the band, and the way to the wall
    signal refused()
    signal opened()

    property double asked: 0
    property bool answered: false
    property bool good: false

    // "facts" are six lines in the order MELCHIOR, BALTHASAR, CASPER, twice. Every wrong try adds three more.
    function ask(facts) {
        rest.stop();
        asked = Date.now(); answered = false; good = false;
        const lines = facts.map((f, i) => [[2, 0, 1][i % 3], f]);
        past.slice(-4).forEach((when, i) => {
            const n = tries - Math.min(4, past.length) + i + 1;
            lines.push([2, "TRY " + n + ": REFUSED"], [0, "AT " + Qt.formatDateTime(new Date(when), "HH:mm:ss")], [1, ago(asked - when) + " AGO"]);
        });
        reel = lines;
        mode = "think";
    }
    function ago(ms) { const s = Math.round(ms / 1000); return s < 60 ? s + " S" : s < 3600 ? Math.floor(s / 60) + " MIN" : Math.floor(s / 3600) + " H" }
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
            if (t.good) { t.mode = "yes"; open.start(); return }
            t.tries++; t.past = t.past.concat([t.asked]);
            t.mode = "no"; rest.restart(); t.refused();
        }
    }
    Timer { id: rest; interval: Look.motion ? t.verdict + 2200 : 2500; onTriggered: if (t.mode === "no") t.mode = "rest" }
    Timer { id: open; interval: Look.motion ? t.whole : 1; onTriggered: t.opened() }
}
