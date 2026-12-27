import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// One status cell. Color AND pattern carry the state, so the amber look and color-blind users can read it.
Item {
    id: c
    property real r: 34
    property string mode: "idle"   // idle, busy, ok, warn, bad
    width: r * 1.74; height: r * 2
    Poly {
        anchors.fill: parent
        points: Geo.hex(c.r * 0.87, c.r, c.r * 0.95)
        stroke: c.mode === "ok" ? Look.ok : c.mode === "warn" ? Look.warn : c.mode === "bad" ? Look.bad : Qt.alpha(Look.line, c.mode === "busy" ? 0.8 : 0.3)
        line: c.mode === "warn" ? 3 : 2
        fill: c.mode === "busy" ? Qt.alpha(Look.line, 0.75) : c.mode === "ok" ? Qt.alpha(Look.ok, 0.16) : c.mode === "bad" ? Look.bad : "transparent"
        stripe: c.mode === "warn" ? Look.warn : "transparent"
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
    // A fault breathes slowly: about one time every two seconds.
    SequentialAnimation on opacity {
        running: c.mode === "bad" && Look.motion; loops: Animation.Infinite; alwaysRunToEnd: true
        NumberAnimation { to: 0.5; duration: 900 }
        NumberAnimation { to: 1; duration: 900 }
    }
}
