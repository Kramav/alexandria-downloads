.pragma library
// Shapes as lists of points. All outlines are convex, which keeps the clipping simple.
function pts(a) { var o = []; for (var i = 0; i < a.length; i += 2) o.push(Qt.point(a[i], a[i + 1])); return o }
function close(p) { return p.length ? p.concat([p[0]]) : p }
function hex(cx, cy, r) {
    var p = [];
    for (var i = 0; i < 6; i++) { var a = Math.PI / 3 * i + Math.PI / 6; p.push(Qt.point(cx + r * Math.cos(a), cy + r * Math.sin(a))) }
    return p
}
// A box with its top-right and bottom-left corners cut off.
function cut(x, y, w, h, c) { return pts([x, y, x + w - c, y, x + w, y + c, x + w, y + h, x + c, y + h, x, y + h - c]) }
function move(p, dx, dy) { return p.map(function (q) { return Qt.point(q.x + dx, q.y + dy) }) }
// The part of a shape below a horizontal line: used to fill a block like a water tank.
function below(p, y) {
    var o = [];
    for (var i = 0; i < p.length; i++) {
        var a = p[i], b = p[(i + 1) % p.length];
        if (a.y >= y) o.push(a);
        if ((a.y >= y) !== (b.y >= y)) o.push(Qt.point(a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y), y));
    }
    return o
}
// Slanted stripes inside a shape: the "high, look soon" pattern.
function hatch(p, step) {
    var lo = 1e9, hi = -1e9, out = [];
    p.forEach(function (q) { lo = Math.min(lo, q.x + q.y); hi = Math.max(hi, q.x + q.y) });
    for (var k = lo + step / 2; k < hi; k += step) {
        var s = [];
        for (var i = 0; i < p.length; i++) {
            var a = p[i], b = p[(i + 1) % p.length], fa = a.x + a.y - k, fb = b.x + b.y - k;
            if ((fa < 0) !== (fb < 0)) { var t = fa / (fa - fb); s.push(Qt.point(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)) }
        }
        if (s.length === 2) out.push(s);
    }
    return out
}
