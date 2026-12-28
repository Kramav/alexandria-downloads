.pragma library
// Everything that is only arithmetic: the camera, the stones, the times. No drawing here.
function clamp(x, a, b) { return Math.max(a, Math.min(b, x)) }
function ramp(t, a, b) { return clamp((t - a) / (b - a), 0, 1) }
function ease(x) { return x * x * (3 - 2 * x) }
function pts(a) { var o = []; for (var i = 0; i < a.length; i += 2) o.push(Qt.point(a[i], a[i + 1])); return o }
// A box with its top-right and bottom-left corners cut off, closed.
function cut(x, y, w, h, c) { return pts([x, y, x + w - c, y, x + w, y + c, x + w, y + h, x + c, y + h, x, y + h - c, x, y]) }

// The camera for 1 to 6 stones: [distance on the floor, height of the picture middle on the screen, step in degrees]
var CAMERA = [null, [100, 581, 17], [100, 581, 17], [100, 581, 17], [250, 591, 17], [400, 600, 15], [400, 600, 15]];
var FOCUS = 1200, TALL = 1020, WIDE = 320, DEEP = 64;
// Stone i of n: [x, z, turned by this many degrees]
function place(i, n) {
    var a = (i - (n - 1) / 2) * CAMERA[n][2] * Math.PI / 180;
    return [1600 * Math.sin(a), -1500 * Math.cos(a), -0.75 * a * 180 / Math.PI];
}
// {x, y, z, yaw, mid}. near: 0 = the whole ring, 1 = in front of stone i
function camera(n, i, near) {
    var far = CAMERA[n], p = place(clamp(i, 0, n - 1), n), r = p[2] * Math.PI / 180;
    function mix(a, b) { return a + (b - a) * near }
    return { x: mix(0, p[0] + 1180 * Math.sin(r)), y: 150, z: mix(far[0], p[1] + 1180 * Math.cos(r)), yaw: mix(0, -p[2]), mid: mix(far[1], 739) };
}
function mul(a, b) {
    var o = [];
    for (var r = 0; r < 4; r++) for (var c = 0; c < 4; c++) { var s = 0; for (var k = 0; k < 4; k++) s += a[r * 4 + k] * b[k * 4 + c]; o.push(s) }
    return o;
}
function move(x, y, z) { return [1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z, 0, 0, 0, 1] }
function turnY(d) { var a = d * Math.PI / 180, c = Math.cos(a), s = Math.sin(a); return [c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0, 0, 0, 0, 1] }
function turnX(d) { var a = d * Math.PI / 180, c = Math.cos(a), s = Math.sin(a); return [1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0, 0, 0, 0, 1] }
// From the room to the screen. y points down, as on the screen; the floor is y = 0.
function view(cam) {
    var m = mul(turnX(8), mul(turnY(cam.yaw), move(-cam.x, cam.y, -cam.z)));
    // Depth is flattened to 0, so that nothing is cut away by the edges of the depth range.
    var look = [FOCUS, 0, -960, 0, 0, FOCUS, -cam.mid, 0, 0, 0, 0, 0, 0, 0, -1, 0];
    return mul(look, m);
}
// The flat faces of a stone, each as "its own plane -> the room"
function face(place, which) {
    var base = mul(move(place[0], 0, place[1]), turnY(place[2]));
    if (which === "left") return mul(base, mul(move(-WIDE / 2, 0, -DEEP), turnY(-90)));
    if (which === "right") return mul(base, mul(move(WIDE / 2, 0, 0), turnY(90)));
    if (which === "floor") return mul(base, turnX(90));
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
    var show = ask ? 0.8 : 2, one = 1.6 + show + 0.2, talk = one + 3.2;
    return { logo: 1.6, show: show, one: one, ring: one + 2.6, talk: talk, read: n ? talk + 0.7 * n : one + 1 };
}
function clock(s) { s = Math.max(0, Math.floor(s)); return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0") }
