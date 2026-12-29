import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// One status cell. Color AND pattern carry the state, so the amber look and color-blind users can read it.
Item {
    id: c
    property real r: 34
    property color fault: Look.bad        // color of "bad"
    property color work: Look.line        // color of "busy"
    property bool loud: false             // busy and warn are filled with "work"
    property string mode: "idle"   // idle, busy, ok, warn, bad
    width: r * 1.74; height: r * 2
    Poly {
        anchors.fill: parent
        points: Geo.hex(c.r * 0.87, c.r, c.r * 0.95)
        stroke: c.mode === "ok" ? Look.ok : c.mode === "bad" ? c.fault : c.loud && c.mode !== "idle" ? c.work : c.mode === "warn" ? Look.warn : Qt.alpha(Look.line, c.mode === "busy" ? 0.8 : 0.3)
        line: c.mode === "warn" ? 3 : 2
        fill: c.loud && (c.mode === "busy" || c.mode === "warn") ? c.work : c.mode === "busy" ? Qt.alpha(Look.line, 0.75) : c.mode === "ok" ? Qt.alpha(Look.ok, 0.16) : c.mode === "bad" ? c.fault : "transparent"
        stripe: c.mode === "warn" && !c.loud ? Look.warn : "transparent"
        step: c.r * 0.55
    }
    Shape {
        anchors.fill: parent; visible: c.mode === "bad"
        ShapePath {
            strokeColor: Look.bg; strokeWidth: c.r * 0.17; fillColor: "transparent"
            PathMultiline {
                paths: { const x = c.r * 0.87, y = c.r, d = c.r * 0.38; return [Geo.pts([x - d, y - d, x + d, y + d]), Geo.pts([x + d, y - d, x - d, y + d])] }
            }
        }
    }
}
