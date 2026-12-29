import QtQuick
import qs.kit
import "Cells.js" as Cells
// One MAGI block on the wall: a grid of hexagons that only change their color. See Cells.js for the pictures.
// It draws 15 times a second while something moves (4 times after the first minute), and not at all while nothing changes.
Canvas {
    id: c
    property int n: 0
    property string name: ""
    property string word: ""
    property string level: "low"          // low, high or full
    property string kind: "load"
    property real much: 0
    property real yellow: 0
    property real red: 0
    property bool still: false            // no fading and no motion
    property bool asleep: false           // nobody can see the wall
    property int pause: 66                // time between two pictures, in milliseconds
    readonly property var grid: Cells.cells(n)
    readonly property var shape: Cells.SHAPE[n]
    readonly property bool moves: !still && ["growth", "corruption", "betrayal", "runaway", "meltdown"].indexOf(kind) >= 0
    property bool fading: false
    property var now: []                  // the color of each cell in this picture
    property var aside: [0, 0, 0, 0, 0]
    property real edge: level === "low" ? 0 : 1
    property color rim: level === "full" ? Look.bad : Look.warn
    Behavior on rim { enabled: !c.still; ColorAnimation { duration: 300 } }
    Behavior on edge { enabled: !c.still; NumberAnimation { duration: 300 } }
    readonly property var paint: ({ g: Look.area, y: Look.warn, r: Look.bad, h: Qt.tint(Look.bad, Qt.alpha(Look.ink, 0.65)), d: Qt.darker(Look.bg, 1) })

    // Room at the sides, because the slices of CASPER move out of the block.
    readonly property int room: 70
    x: shape.box[0] - room; y: shape.box[1] - 5
    width: shape.box[2] + 2 * room; height: shape.box[3] + 10
    renderStrategy: Canvas.Cooperative

    readonly property string sum: [kind, much, yellow, red, level, word, Look.warn, Look.area, Look.line, Look.serif, still].join()
    onSumChanged: { fading = true; if (!asleep) step() }
    onAsleepChanged: if (!asleep) step()
    // A failure can stay for hours. After its first minute it moves in 4 pictures a second, to leave the processor to your programs.
    property bool fresh: true
    onKindChanged: { fresh = true; minute.restart() }
    Timer { id: minute; interval: 60000; onTriggered: c.fresh = false }
    Timer { interval: c.moves && !c.fresh ? Math.max(250, c.pause) : c.pause; repeat: true; running: !c.asleep && (c.moves || c.fading); onTriggered: c.step() }
    onAvailableChanged: step()

    function step() {
        const T = Date.now() / 1000 % 100000, part = still || pause > 200 ? 1 : 0.42, list = grid.list, out = [];
        let busy = edge > 0 && edge < 1;
        for (let i = 0; i < list.length; i++) {
            const to = paint[Cells.want(list[i], grid.steps, kind, much, yellow, red, T)], was = now[i];
            if (!was || part === 1) { out.push([to.r, to.g, to.b]); continue }
            const d = [to.r - was[0], to.g - was[1], to.b - was[2]];
            if (Math.abs(d[0]) + Math.abs(d[1]) + Math.abs(d[2]) < 0.02) { out.push([to.r, to.g, to.b]); continue }
            busy = true;
            out.push([was[0] + d[0] * part, was[1] + d[1] * part, was[2] + d[2] * part]);
        }
        aside = aside.map((v, i) => { const to = kind === "betrayal" ? Cells.aside(i, much, still ? 0 : T) : 0, next = v + (to - v) * part; if (Math.abs(to - next) > 0.5) { busy = true; return next } return to });
        now = out; fading = busy;
        requestPaint();
    }
    function css(v) { return "rgb(" + Math.round(v[0] * 255) + "," + Math.round(v[1] * 255) + "," + Math.round(v[2] * 255) + ")" }
    function outline(g) { const p = shape.p; g.beginPath(); g.moveTo(p[0], p[1]); for (let i = 2; i < p.length; i += 2) g.lineTo(p[i], p[i + 1]); g.closePath() }
    function block(g, top, bottom) {
        const s = shape, list = grid.list;
        g.save(); outline(g); g.clip();
        g.fillStyle = Look.bg; g.fillRect(s.box[0], s.box[1], s.box[2], s.box[3]);
        for (const big of [false, true]) for (let i = 0; i < list.length; i++) {
            const q = list[i];
            if (q.text !== big || q.y < top - 24 || q.y > bottom + 24) continue;
            const r = big ? 23.8 : 22, w = r * 0.866;      // behind the words there are no lines
            g.fillStyle = css(now[i]); g.beginPath();
            g.moveTo(q.x, q.y - r); g.lineTo(q.x + w, q.y - r / 2); g.lineTo(q.x + w, q.y + r / 2); g.lineTo(q.x, q.y + r); g.lineTo(q.x - w, q.y + r / 2); g.lineTo(q.x - w, q.y - r / 2);
            g.closePath(); g.fill();
        }
        if (edge > 0) {        // the striped edge
            g.globalAlpha = edge; g.save(); g.beginPath();
            const p = s.p, k = p.length;
            g.lineWidth = 40; g.strokeStyle = rim; outline(g); g.stroke();
            // Stripes only over the edge: a ring of four-cornered pieces, one for each side.
            const mx = s.box[0] + s.box[2] / 2, my = s.box[1] + s.box[3] / 2;
            g.strokeStyle = Look.bg; g.lineWidth = 14.4;
            for (let i = 0; i < k; i += 2) {
                const ax = p[i], ay = p[i + 1], bx = p[(i + 2) % k], by = p[(i + 3) % k], l = Math.hypot(bx - ax, by - ay);
                let nx = -(by - ay) / l, ny = (bx - ax) / l;
                if ((mx - ax) * nx + (my - ay) * ny < 0) { nx = -nx; ny = -ny }
                const ux = (bx - ax) / l, uy = (by - ay) / l;
                g.save(); g.beginPath(); g.moveTo(ax, ay); g.lineTo(bx, by); g.lineTo(bx + nx * 20 - ux * 8, by + ny * 20 - uy * 8); g.lineTo(ax + nx * 20 + ux * 8, ay + ny * 20 + uy * 8); g.closePath(); g.clip();
                const low = Math.min(ax, bx) + Math.min(ay, by) - 60, high = Math.max(ax, bx) + Math.max(ay, by) + 60;
                g.beginPath();
                for (let v = Math.floor(low / 40) * 40; v < high; v += 40) { const x0 = Math.min(ax, bx) - 40, x1 = Math.max(ax, bx) + 40; g.moveTo(x0, v - x0); g.lineTo(x1, v - x1) }
                g.stroke(); g.restore();
            }
            g.restore(); g.globalAlpha = 1;
        }
        g.fillStyle = Look.bg; g.textAlign = "center";
        spaced(g, name, s.x, s.y - 28);
        g.font = "900 56px '" + Look.serif + "'"; g.fillText(word, s.x, s.y + 34);
        g.restore();
        g.lineWidth = 5; g.strokeStyle = level === "full" ? Look.bad : Look.line; outline(g); g.stroke();
    }
    function spaced(g, text, x, y) {       // a canvas has no letter spacing of its own
        g.font = "600 34px '" + Look.narrow + "'"; g.textAlign = "left";
        const wide = text.split("").map(ch => g.measureText(ch).width + 2), all = wide.reduce((a, b) => a + b, -2);
        let at = x - all / 2;
        text.split("").forEach((ch, i) => { g.fillText(ch, at, y); at += wide[i] });
        g.textAlign = "center";
    }
    onPaint: {
        if (!now.length) return;
        const g = getContext("2d"), top = shape.box[1];
        g.reset(); g.clearRect(0, 0, width, height); g.translate(-x, -y);
        if (aside.every(v => v === 0)) { block(g, -1e4, 1e4); return }
        Cells.CUT.forEach((q, i) => {
            g.save(); g.translate(aside[i], 0); g.beginPath(); g.rect(x - 100, top + q[0], width + 200, q[1] - 3); g.clip();
            block(g, top + q[0], top + q[0] + q[1]); g.restore();
        });
    }
}
