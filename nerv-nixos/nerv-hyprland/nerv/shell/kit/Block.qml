import QtQuick
import qs.kit
import "Cells.js" as Cells
// The cells of one MAGI block. Dark, a little uneven, and the number of filled cells is the reading.
// It is drawn again only when something changes, and "pause" milliseconds apart while something moves.
Canvas {
    id: c
    property int n: 0
    property real k: 0.98
    property real u: 0                    // filled part, 0 to 1
    property real act: 0                  // how busy it is, 0 to 1: so many cells flicker
    property real hot: 0                  // how far the yellow has come in from the outer corner
    property string kind: ""              // a failure, see Cells.fail
    property real much: 0
    property real talk: 0                 // 1: the lines of a debate need more room in the middle
    property real lift: 0                 // it speaks now
    property real rise: 0                 // how far a yes has filled it
    property bool hollow: false           // old numbers
    property bool number: true            // room for a number below the word
    property color base: Look.area        // color of the cells
    property bool strong: false           // brighter cells, for votes
    property color flood: Look.ok         // this color spreads from the inner corner ...
    property real wash: 0                 // ... so far
    property color rim: Look.line
    property real edge: 0                 // strength of the outline
    property bool still: false
    property bool asleep: false
    property int pause: 200
    readonly property var shape: Cells.block(n, k)
    readonly property bool failMoves: ["corruption", "meltdown", "growth", "runaway"].indexOf(kind) >= 0
    readonly property bool moves: !still && !hollow && (act > 0.005 || failMoves)
    // A failure can stay for hours. After its first minute it moves in 4 pictures a second.
    property bool fresh: true
    onKindChanged: { fresh = true; minute.restart() }
    Timer { id: minute; interval: 60000; onTriggered: c.fresh = false }
    Timer { interval: Math.max(c.pause, c.failMoves && c.fresh ? 100 : 200); repeat: true; running: c.moves && !c.asleep; onTriggered: c.requestPaint() }
    readonly property string sum: [k, u.toFixed(3), hot.toFixed(3), kind, much, talk.toFixed(2), lift.toFixed(2), rise.toFixed(3), hollow, number, base, strong, flood, wash.toFixed(3), rim, edge.toFixed(2), Look.warn, Look.bad].join()
    onSumChanged: if (!asleep) requestPaint()
    onAsleepChanged: if (!asleep) requestPaint()
    onAvailableChanged: requestPaint()
    x: shape.x - 30; y: shape.y - 4; width: shape.w + 60; height: shape.h + 8
    renderStrategy: Canvas.Cooperative

    onPaint: {
        const g = getContext("2d"), s = shape, T = still ? 0 : Date.now() / 1000 % 100000;
        g.reset(); g.clearRect(0, 0, width, height); g.translate(30, 4);
        const css = v => Qt.rgba(v.r, v.g, v.b, 1), colors = { r: css(Look.bad), y: css(Look.warn), h: Qt.tint(Look.bad, Qt.rgba(1, 1, 1, 0.62)) };
        const calm = css(base), good = css(Look.ok), ink = css(Look.ink), other = css(flood), mix = (a, b, x) => a + (b - a) * x;
        const half = mix(hot > 0.5 && number ? 106 : 80, 110, talk) * (k < 0.8 ? 0.92 : 1), down = mix(54, 88, talk), wide = kind || hot > 0.5 ? 106 : 46;
        function hex(x, y, r, color, o, line) {
            g.globalAlpha = Math.max(0, Math.min(1, o)); g.beginPath();
            const w = r * 0.866; g.moveTo(x, y - r); g.lineTo(x + w, y - r / 2); g.lineTo(x + w, y + r / 2); g.lineTo(x, y + r); g.lineTo(x - w, y + r / 2); g.lineTo(x - w, y - r / 2); g.closePath();
            if (line) { g.strokeStyle = color; g.lineWidth = 1; g.stroke() } else { g.fillStyle = color; g.fill() }
        }
        for (const q of s.list) {
            if (q.dx < half && q.dy > -46 && q.dy < down || number && talk < 0.5 && q.dy > 50 && q.dy < 82 && q.dx < wide) continue;
            const lit = q.j < u;
            if (rise > 0 && q.j < rise) { hex(q.x, q.y, 13.3, good, 0.62 + 0.16 * q.z); continue }
            const f = kind ? Cells.fail(kind, much, q, T, s.steps) : null;
            if (f) {
                if (!f[1]) hex(q.x, q.y, 13, ink, 0.14, true);
                else hex(q.x + (kind === "betrayal" ? Cells.CUT[q.j < 0.36 ? 0 : q.j < 0.7 ? 1 : 2] * (0.5 + much * 0.6) : 0), q.y, 13.3, colors[f[0]], f[1]);
                continue;
            }
            if (hollow) { hex(q.x, q.y, 13, ink, lit ? 0.5 : 0.1, true); continue }
            const swept = wash > 0 && q.di * 0.8 + q.z * 0.12 < wash;
            let color = swept ? other : calm, o = !lit ? 0.16 + 0.07 * q.z : swept || strong ? 0.6 + 0.25 * q.z : 0.27 + 0.2 * q.z + 0.1 * (1 - Cells.clamp(q.di));
            if (act > 0 && !still) {
                const at = T * 4 + q.z * 9, turn = Math.floor(at);
                if (Cells.chance(q.n * 3.1 + turn * 17 + n) < act * (lit ? 0.62 : 0.2)) o += lit ? 0.5 * (1 - (at - turn) * 0.8) : 0.3 * (1 - (at - turn));
            }
            o *= 1 + lift * 0.55;
            if (hot > 0 && q.co + q.z * 0.2 < hot * 1.45) { color = colors.y; o = lit ? 0.72 + 0.22 * q.z : 0.4 }
            hex(q.x, q.y, lit ? 13.3 : 13, color, o, !lit);
        }
        if (edge > 0) {
            g.globalAlpha = Math.min(1, edge); g.strokeStyle = css(rim); g.lineWidth = 1.2; g.beginPath();
            s.p.forEach((q, i) => i ? g.lineTo(q[0], q[1]) : g.moveTo(q[0], q[1])); g.closePath(); g.stroke();
        }
        g.globalAlpha = 1;
    }
}
