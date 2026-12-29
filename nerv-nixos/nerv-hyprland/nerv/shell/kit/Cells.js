.pragma library
// The hexagons inside the MAGI blocks, and the color that each one wants.
// Block 0 is BALTHASAR (memory), 1 is CASPER (graphics or drives), 2 is MELCHIOR (processor).
var SHAPE = [
    { x: 435, y: 117, p: [245, 2, 625, 2, 625, 182, 545, 262, 325, 262, 245, 182], box: [245, 2, 380, 260], from: [435, 0] },
    { x: 160, y: 522, p: [5, 362, 245, 362, 345, 462, 345, 632, 5, 632], box: [5, 362, 340, 270], from: [0, 640] },
    { x: 710, y: 522, p: [865, 362, 625, 362, 525, 462, 525, 632, 865, 632], box: [525, 362, 340, 270], from: [870, 640] }
];
var R = 23, made = [null, null, null];
function clamp(x) { return Math.max(0, Math.min(1, x)) }
function inside(p, x, y) {
    var r = false;
    for (var i = 0, j = p.length - 2; i < p.length; j = i, i += 2)
        if ((p[i + 1] > y) !== (p[j + 1] > y) && x < (p[j] - p[i]) * (y - p[i + 1]) / (p[j + 1] - p[i + 1]) + p[i]) r = !r;
    return r
}
// Every cell gets its numbers once: turn (its place in the infection), hot (distance from the middle), up (from the middle of the bottom), gap (distance
// from the nearest hole), text (it lies behind the words) and two fixed chances. The same picture on every computer.
function cells(n) {
    if (made[n]) return made[n];
    var s = SHAPE[n], b = s.box, list = [], seed = 7 + n * 13;
    function chance() { seed = seed * 16807 % 2147483647; return seed / 2147483647 }
    for (var j = 0; j * R * 1.5 < b[3] + R; j++) for (var i = 0; i * R * 1.732 < b[2] + 2 * R; i++) {
        var x = b[0] + i * R * 1.732 + (j % 2) * R * 0.866, y = b[1] + j * R * 1.5, near = inside(s.p, x, y);
        for (var a = 0; a < 6 && !near; a++) near = inside(s.p, x + 21 * Math.cos(a * Math.PI / 3), y + 21 * Math.sin(a * Math.PI / 3));
        if (near) list.push({ x: x, y: y });
    }
    var N = list.length, beside = list.map(function (c) { return list.map(function (d, k) { return k }).filter(function (k) { var d = Math.hypot(c.x - list[k].x, c.y - list[k].y); return d > 1 && d < 44 }) });
    // The infection starts at the outer corner. Each step into a cell has its own price, so it grows in branches.
    var price = list.map(function () { return 0.15 + Math.pow(chance(), 3) * 6 }), at = list.map(function () { return 1e9 }), open = list.map(function (c, k) { return k });
    var first = open.reduce(function (m, k) { return Math.hypot(list[k].x - s.from[0], list[k].y - s.from[1]) < Math.hypot(list[m].x - s.from[0], list[m].y - s.from[1]) ? k : m }, 0);
    at[first] = 0;
    while (open.length) {
        var m = open.reduce(function (p, q) { return at[q] < at[p] ? q : p });
        open.splice(open.indexOf(m), 1);
        beside[m].forEach(function (k) { at[k] = Math.min(at[k], at[m] + price[k]) });
    }
    list.map(function (c, k) { return k }).sort(function (p, q) { return at[p] - at[q] }).forEach(function (k, turn) { list[k].turn = (turn + 0.5) / N });
    var holes = [[b[0] + 70, b[1] + 60, 62], [b[0] + 300, b[1] + 95, 54], [b[0] + 170, b[1] + 225, 46]];
    list.forEach(function (c) {
        c.r = chance(); c.g = chance(); c.way = -1;
        c.hot = Math.hypot(c.x - s.x, c.y - s.y - 5) / 230;
        c.up = Math.hypot((c.x - s.x) * 0.8, c.y - (b[1] + b[3] * 0.98)) / 250;
        c.gap = Math.min.apply(null, holes.map(function (h) { return Math.hypot(c.x - h[0], c.y - h[1]) / h[2] }));
        c.text = Math.abs(c.x - s.x) < 112 && c.y > s.y - 62 && c.y < s.y + 44;
    });
    // The snake of a runaway program walks around the words. It always takes the neighbor with the fewest ways on.
    var here = list.reduce(function (p, c, k) { return !c.text && (p < 0 || c.turn < list[p].turn) ? k : p }, -1), steps = 0;
    function free(k) { return beside[k].filter(function (q) { return !list[q].text && list[q].way < 0 }) }
    while (here >= 0) {
        list[here].way = steps++;
        var next = free(here).sort(function (p, q) { return free(p).length - free(q).length || p - q });
        here = next.length ? next[0] : -1;
    }
    made[n] = { list: list, steps: steps };
    return made[n]
}
// kind: load, growth, runaway, meltdown, amnesia, corruption or betrayal. much: 0 to 1, how bad.
// yellow and red: how much of the block they hold, only for load. T: seconds, for the kinds that move.
// Gives back one letter: g calm, y warning, r red, h white-hot, d dead.
function want(c, steps, kind, much, yellow, red, T) {
    if (kind === "load") {
        if (c.text) return red > 0.5 ? "r" : yellow > 0.5 ? "y" : "g";
        return c.turn < red * 1.02 && red ? "r" : c.turn < yellow * 1.02 && yellow ? "y" : "g"
    }
    if (kind === "growth") {      // the cells multiply from inside, and the newest ones still flicker
        var height = c.text ? 0.62 : c.up + c.r * 0.16, edge = much * 0.95;
        return height < edge - 0.1 || height < edge && Math.sin(T * 3.2 + c.g * 20) > -0.2 ? "y" : "g"
    }
    if (kind === "amnesia") {
        if (c.text) return "r";
        var o = c.gap / (0.25 + much * 0.95);
        return o < 1 ? "d" : o < 1.45 ? "r" : o < 1.9 ? "y" : "g"
    }
    if (kind === "corruption") {
        if (c.text) return "r";
        if (c.r > much) return "g";
        var f = Math.sin(Math.floor(T * (1 + much * 2) + c.g * 9) * 12.9 + c.r * 78) * 0.5 + 0.5;
        return f < 0.5 ? "r" : f < 0.75 ? "y" : f < 0.86 ? "d" : "g"
    }
    if (kind === "betrayal") return c.text || c.turn < much * 0.95 ? "r" : c.turn < much * 1.6 ? "y" : "g";
    if (kind === "runaway") {
        if (c.text) return "y";
        var behind = ((T * (5 + much * 9)) % steps - c.way + steps) % steps;
        return c.way >= 0 && behind < Math.min(4 + much * 22, steps * 0.8) ? "y" : "g"
    }
    var h = c.text ? 0 : c.hot + 0.04 * Math.sin(T * 2.4 + c.r * 6), w = much * 1.05;
    return h < w * 0.5 ? "h" : h < w * 0.78 ? "r" : h < w * 0.95 ? "y" : "g"
}
// The slices of CASPER when the graphics chip was restarted: top, height and place to the side.
var CUT = [[-3, 52, -16], [49, 30, 26], [79, 66, -34], [145, 40, 14], [185, 90, -8]];
function aside(i, much, T) { return (CUT[i][2] + (i % 2 ? 1 : -1) * (Math.sin(Math.floor(T * (2 + much * 3) + i * 3) * 7.1) > 0.55 ? 22 : 0)) * much * 1.3 }
