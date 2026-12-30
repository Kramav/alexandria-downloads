.pragma library
// The hexagons inside the MAGI blocks. Block 0 is BALTHASAR (memory), 1 is CASPER (graphics or drives), 2 is MELCHIOR (processor).
// All places are measured from the middle of the MAGI, before the size k.
var SHAPE = [
    { name: "BALTHASAR · 2", p: [[-190, -330], [190, -330], [190, -150], [110, -70], [-110, -70], [-190, -150]], x: 0, y: -215, side: 0 },
    { name: "CASPER · 3", p: [[-430, 30], [-190, 30], [-90, 130], [-90, 300], [-430, 300]], x: -275, y: 180, side: -6 },
    { name: "MELCHIOR · 1", p: [[430, 30], [190, 30], [90, 130], [90, 300], [430, 300]], x: 275, y: 180, side: 6 }
];
// The lines between the blocks: from, to, and the two places.
var LINKS = [[0, 1, -150, -110, -240, 30], [0, 2, 150, -110, 240, 30], [1, 2, -90, 230, 90, 230]];
var R = 15.5, made = {};
function clamp(x) { return Math.max(0, Math.min(1, x)) }
function soft(x) { x = clamp(x); return x * x * (3 - 2 * x) }
function chance(n) { var x = Math.sin(n * 127.1) * 43758.5; return x - Math.floor(x) }
function inside(p, x, y) {
    var r = false;
    for (var i = 0, j = p.length - 1; i < p.length; j = i++)
        if ((p[i][1] > y) !== (p[j][1] > y) && x < (p[j][0] - p[i][0]) * (y - p[i][1]) / (p[j][1] - p[i][1]) + p[i][0]) r = !r;
    return r
}
// One block in the size k, measured from its own upper left corner. Every cell gets its numbers once:
//   j: its place in the filling, from the bottom up. z: a fixed chance. co: distance from the outer corner. di: from the inner corner.
//   dx, dy: from the middle of the words. way: its place in the walk of a runaway program.
function block(n, k) {
    var id = n + " " + Math.round(k * 1000);
    if (made[id]) return made[id];
    var s = SHAPE[n], p = s.p.map(function (q) { return [q[0] * k, q[1] * k] }), xs = p.map(function (q) { return q[0] }), ys = p.map(function (q) { return q[1] });
    var x0 = Math.min.apply(null, xs), x1 = Math.max.apply(null, xs), y0 = Math.min.apply(null, ys), y1 = Math.max.apply(null, ys);
    p = p.map(function (q) { return [q[0] - x0, q[1] - y0] });
    var mx = s.x * k + s.side - x0, my = s.y * k - y0, list = [], w = R * Math.sqrt(3), count = 0;
    for (var j = 0; j * R * 1.5 < y1 - y0 + R; j++) for (var i = 0; i * w < x1 - x0 + w; i++, count++) {
        var x = i * w + (j % 2) * w / 2, y = j * R * 1.5, all = true;
        for (var a = 0; a < 6 && all; a++) all = inside(p, x + 13.4 * Math.cos(Math.PI / 3 * a + Math.PI / 6), y + 13.4 * Math.sin(Math.PI / 3 * a + Math.PI / 6));
        if (all) list.push({ x: x, y: y, n: count, z: chance(count + n * 99), way: -1 });
    }
    var co = n === 0 ? [0, 0] : n === 1 ? [0, y1 - y0] : [x1 - x0, y1 - y0], di = n === 0 ? [190 * k, y1 - y0] : n === 1 ? [290 * k, 50 * k] : [50 * k, 50 * k];
    list.sort(function (a, b) { return b.y - a.y || a.x - b.x });
    list.forEach(function (c, at) {
        c.j = at / list.length; c.co = Math.hypot(c.x - co[0], c.y - co[1]) / (430 * k); c.di = Math.hypot(c.x - di[0], c.y - di[1]) / (300 * k);
        c.dx = Math.abs(c.x - mx); c.dy = c.y - my;
    });
    // The walk goes around the words, always to the neighbor with the fewest ways on.
    var free = list.map(function (c) { return !(c.dx < 112 && c.dy > -46 && c.dy < 88) }), near = list.map(function (c, a) {
        return list.map(function (d, b) { return b }).filter(function (b) { return b !== a && free[b] && Math.hypot(c.x - list[b].x, c.y - list[b].y) < w * 1.1 }) });
    var here = free.indexOf(true), steps = 0;
    function open(q) { return near[q].filter(function (b) { return list[b].way < 0 }) }
    while (here >= 0) {
        list[here].way = steps++;
        var next = open(here).sort(function (a, b) { return open(a).length - open(b).length || a - b });
        here = next.length ? next[0] : -1;
    }
    made[id] = { p: p, x: x0, y: y0, w: x1 - x0, h: y1 - y0, mx: mx, my: my, list: list, steps: steps };
    return made[id]
}
// How a block shows its own failure: [color, strength], strength 0 = only a faint outline. Colors: r red, y yellow, h hot.
//   amnesia: lost cells. corruption: cells flip. betrayal: cut in slices. meltdown: hot from the middle. full: at its limit.
//   growth: yellow from the middle of the bottom. runaway: a yellow snake that never stops.
function fail(kind, much, c, T, steps) {
    if (kind === "amnesia") return chance(c.n * 5.3) < 0.1 + 0.3 * much ? ["r", 0] : ["r", 0.55 + 0.35 * c.z];
    if (kind === "corruption") {
        var f = chance(c.n * 3.7 + Math.floor(T * 1.6 + c.z * 3));
        return f < 0.3 ? ["r", 0.95] : f < 0.5 ? ["y", 0.8] : f < 0.6 ? ["r", 0] : ["r", 0.35]
    }
    if (kind === "betrayal") return ["r", 0.5 + 0.35 * c.z];
    if (kind === "meltdown") {
        var d = Math.min(1, Math.hypot(c.dx, c.dy) / 210) + 0.08 * Math.sin(T * 3 + c.z * 6), w = 0.35 + 0.4 * much;
        return d < w ? ["h", 0.85] : ["r", 0.8 - 0.35 * d]
    }
    if (kind === "full") return ["r", 0.6 + 0.3 * c.z];
    if (kind === "growth") {
        var up = c.di * 0.95 + c.z * 0.16, edge = 0.1 + much * 1.1;
        return up < edge - 0.12 || up < edge && Math.sin(T * 3.2 + c.z * 20) > -0.2 ? ["y", 0.6 + 0.3 * c.z] : null
    }
    if (kind === "runaway") {
        var behind = ((T * (5 + much * 9)) % steps - c.way + steps) % steps, long = Math.min(5 + much * 30, steps * 0.8);
        return c.way >= 0 && behind < long ? ["y", 0.9 - 0.5 * behind / long] : null
    }
    return null
}
var CUT = [0, 26, -20];       // the slices of a chip that was restarted
