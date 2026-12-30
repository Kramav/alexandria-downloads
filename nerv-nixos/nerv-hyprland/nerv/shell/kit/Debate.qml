import QtQuick
import qs.kit
// Plays what nerv-sense says about events: one line after the other, with a green line between two blocks that answer each other.
// It only shows what it gets. Nothing here changes a reading or an answer.
Item {
    id: t
    property bool on: true
    property int pause: 66
    property var said: []                 // [[block, text, second], ...]
    property var queue: []
    property string end: ""               // calm or yes: how it ended
    property real now: 0
    property double from: 0
    property real last: -9                // when the last line came
    property real over: 1e9               // when the talk ends
    readonly property bool active: said.length > 0 || queue.length > 0
    readonly property var order: [1, 0, 2]
    function soft(x) { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x) }
    function add(lines, how) {
        if (!on) return;
        if (!active || now > over) { said = []; from = Date.now(); now = 0; last = -9; end = "" }
        over = 1e9; queue = queue.concat(lines); if (how) end = how;
        if (!queue.length && !said.length) end = "";
        step();
    }
    function clear() { said = []; queue = []; end = ""; over = 1e9 }
    function step() {
        now = (Date.now() - from) / 1000;
        if (queue.length && now - last >= (last < 0 ? 0 : 0.8)) { said = said.concat([[queue[0][0], queue[0][1], now]]); queue = queue.slice(1); last = now }
        if (!queue.length && said.length && over > 1e8 && (end || now - last > 6)) over = last + (end === "yes" ? 6.5 : 2.6);
        if (now > over + 1.1) clear();
    }
    Timer { interval: t.pause; repeat: true; running: t.active; onTriggered: t.step() }
    // What one block adds to its reading: {lines, talk, lift, rise}
    function part(i) {
        const mine = said.filter(l => l[0] === i);
        if (!active) return {};
        const yes = end === "yes" && over < 1e8, turn = yes ? last + 1.6 + order.indexOf(i) * 0.7 : 1e9, rise = yes ? soft((now - turn) / 0.9) * (1 - soft((now - over) / 1)) : 0;
        if (!mine.length) return { rise: rise };
        const first = mine[0][2], late = mine[mine.length - 1][2];
        return { lines: mine.slice(-3).map(l => l[1]), talk: soft((now - first) / 0.35) * (1 - soft((now - Math.min(over, turn + 0.1)) / 0.5)), lift: Math.max(0, 1 - (now - late) / 1.4), rise: rise };
    }
    readonly property var links: {
        const n = said.length; if (n < 2) return [];
        const a = said[n - 2], b = said[n - 1]; if (a[0] === b[0]) return [];
        return [[a[0], b[0], soft((now - b[2]) / 0.35), 1 - soft((now - b[2] - 0.5) / 0.4), "" + Look.ok, false]];
    }
}
