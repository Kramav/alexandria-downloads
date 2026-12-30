.pragma library
// Everything that is only arithmetic: the camera, the stones, the times. No drawing here.
function clamp(x, a, b) { return Math.max(a, Math.min(b, x)) }
function ramp(t, a, b) { return clamp((t - a) / (b - a), 0, 1) }
function ease(x) { return x * x * (3 - 2 * x) }
function pts(a) { var o = []; for (var i = 0; i < a.length; i += 2) o.push(Qt.point(a[i], a[i + 1])); return o }
// A box with its top-right and bottom-left corners cut off, closed.
function cut(x, y, w, h, c) { return pts([x, y, x + w - c, y, x + w, y + c, x + w, y + h, x + c, y + h, x, y + h - c, x, y]) }

// The council for 1 to 6 stones: [distance of the camera, step in degrees, height, foot above the bottom, letters down].
// More stones stand farther away and are lower, so that they stay slabs. The sizes come from the design review of 2026-12-29.
var SIDE = [null, [100, 0, 981, 70, 60], [100, 14, 900, 70, 60], [100, 14, 870, 70, 55], [250, 13.2, 770, 110, 50], [400, 12.9, 680, 140, 40], [400, 12.9, 600, 170, 32]];
var WIDE = 320, DEEP = 64;
// Stone i of n: [x, z, turned by this many degrees]. The camera stands in (0, 0), 150 above the floor, and looks level: every edge stays upright.
function place(i, n) {
    var a = (i - (n - 1) / 2) * SIDE[n][1] * Math.PI / 180;
    return [1500 * Math.sin(a), -SIDE[n][0] - 1500 * Math.cos(a), -0.75 * a * 180 / Math.PI];
}
// Where the council stands on the page. room: {cx, half, floor, tall}. near: 0 = all, 1 = close to stone "at" (may lie between two).
// Gives {f, cx, hy, high, drop}: focus, middle, height of the eye on the page, height of the stones, how far down the letters begin.
function council(n, room, near, at) {
    var q = SIDE[n], zoom = 1 + 0.9 * near, ht = q[2] * room.tall, foot = room.floor - q[3] + (110 + zoom * ht - room.floor + q[3]) * near;
    var last = place(n - 1, n), r = -last[2] * Math.PI / 180, ext = Math.max(160 / (q[0] + 1500), (last[0] + 160 * Math.cos(r)) / (-last[1] - 160 * Math.sin(r)));
    var mid = q[0] + 1500 * Math.cos((n % 2 ? 0 : 0.5) * q[1] * Math.PI / 180), f = Math.min(room.half / ext, 1900) * zoom;
    var p = place(at, n);
    return { f: f, cx: room.cx - near * f * p[0] / -p[1], hy: foot - f * 150 / mid, high: ht * mid / f * zoom, drop: q[4] };
}
function mul(a, b) {
    var o = [];
    for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) { var s = 0; for (var k = 0; k < 4; k++) s += a[r * 4 + k] * b[k * 4 + c]; o.push(s) }
    return o;
}
function move(x, y, z) { return [1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z, 0, 0, 0, 1] }
function turnY(d) { var a = d * Math.PI / 180, c = Math.cos(a), s = Math.sin(a); return [c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0, 0, 0, 0, 1] }
// From the room to the page. y points down, as on the screen; the floor is y = 0. Depth is flattened, so that nothing is cut away.
function view(c) { return [c.f, 0, -c.cx, 0, 0, c.f, -c.hy, c.f * 150, 0, 0, 0, 0, 0, 0, -1, 0] }
// The flat faces of a stone, each as "its own plane -> the room"
function face(place, which) {
    var base = mul(move(place[0], 0, place[1]), turnY(place[2]));
    if (which === "left") return mul(base, mul(move(-WIDE / 2, 0, -DEEP), turnY(-90)));
    if (which === "right") return mul(base, mul(move(WIDE / 2, 0, 0), turnY(90)));
    if (which === "floor") return mul(base, [1, 0, 0, 0, 0, 0, -1, 0, 0, 1, 0, 0, 0, 0, 0, 1]);
    return base;
}
function matrix(v, f) { var m = mul(v, f); return Qt.matrix4x4(m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12], m[13], m[14], m[15]) }
// Does this face look at the camera?
function seen(v, f) {
    var m = mul(v, f);
    function at(x, y) { var w = m[12] * x + m[13] * y + m[15]; return [(m[0] * x + m[1] * y + m[3]) / w, (m[4] * x + m[5] * y + m[7]) / w] }
    var a = at(0, -500), b = at(40, -500), c = at(0, -400);
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]) > 0;
}

// The times of the opening, in seconds. ask: an appointment. n: number of stones, 0 = only 01 speaks
function times(n, ask) {
    var logo = ask ? 0.6 : 1.7, show = ask ? 0.9 : 2, one = logo + show + (ask ? 0.1 : 0.3), talk = one + 3.8;
    return { logo: logo, show: show, one: one, ring: one + 2.6, talk: talk, read: n ? talk + 0.9 * n : one + 1 };
}
function clock(s) { s = Math.max(0, Math.floor(s)); return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0") }
