import QtQuick
import Quickshell
import qs.kit
import "Debate.js" as Debate
// One password trial, for the lock and the login. It holds the clock and the answer, and draws nothing:
// the page only watches it, so a fault in a drawing can never keep a person out or let one in.
Scope {
    id: t
    property string mode: "rest"          // rest, think, yes, no
    property int tries: 0                 // wrong passwords so far, on this whole screen
    property var past: []                 // the times of those wrong passwords
    property var took: []                 // how long each of those checks took, in ms
    property var reel: []                 // what the MAGI read out: [[block, text], ...]; block 0 BALTHASAR, 1 CASPER, 2 MELCHIOR
    readonly property var plain: ({ who: -1, turn: false, lines: [], flips: [], end: 1.8 })
    property var scene: plain             // how the vote goes, see Debate.vote
    // From Enter to the desktop: 7.5, 4.5 or 2.5 seconds. Everything gets quicker together.
    // Each wrong try makes the debate 2 seconds longer, 12 at most. nerv-ctl motion off: no waiting at all.
    property int total: 7500
    readonly property real pace: total >= 7000 ? 1 : total >= 4000 ? 0.7 : 0.42
    readonly property int need: Look.motion ? Math.min(total - 3500 * pace + 2000 * tries, 12000) : 1
    readonly property int verdict: (scene.who < 0 ? 1800 * pace : scene.end * 1000)      // until all three agree
    readonly property int whole: verdict + 1700 * pace       // and then the way to the wall
    property var facts: ({})
    signal refused()
    signal opened()

    property double asked: 0
    property bool answered: false
    property bool good: false

    // "facts" is what the MAGI know now, see Debate.js.
    function ask(known, time) {
        total = time;
        rest.stop();
        asked = Date.now(); answered = false; good = false; scene = plain;
        // A fault in the talk must never stop the check of the password.
        try {
            facts = Object.assign({ tries: tries, past: past, room: Math.max(6, Math.floor(need / 330)) }, known);
            reel = Debate.argue(facts).reel;
        } catch (e) { reel = []; facts = {} }
        mode = "think";
    }
    // The real answer. It waits here until the debate is over.
    function answer(ok) {
        if (mode !== "think" || answered) return;
        answered = true; good = ok;
        wait.interval = Math.max(1, need - (Date.now() - asked)); wait.restart();
    }
    function retype() { if (mode === "no") { rest.stop(); mode = "rest" } }

    Timer {
        id: wait
        onTriggered: {
            // The answer is fixed here. The scene only decides how the picture comes to it.
            try {
                const short = !Look.option("magi.quick") && !!t.facts.since && Date.now() - t.facts.since < 300000;
                if (Look.motion && t.facts.user) t.scene = Debate.vote(t.facts, t.good, Look.option("magi.doubtRight"), Look.option("magi.doubtWrong"), short, [Math.random(), Math.random()]);
            } catch (e) { t.scene = t.plain }
            if (t.good) { t.mode = "yes"; open.start(); return }
            t.tries++; t.past = t.past.concat([t.asked]); t.took = t.took.concat([t.need]);
            t.mode = "no"; rest.restart(); t.refused();
        }
    }
    Timer { id: rest; interval: Look.motion ? t.verdict + 4000 : 2500; onTriggered: if (t.mode === "no") t.mode = "rest" }
    Timer { id: open; interval: Look.motion ? t.whole : 1; onTriggered: t.opened() }
}
