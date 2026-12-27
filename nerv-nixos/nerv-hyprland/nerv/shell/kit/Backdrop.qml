import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// Background color and a faint net of six-sided cells.
Rectangle {
    id: b
    color: Look.bg
    Shape {
        opacity: 0.08; preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Look.line; strokeWidth: 1; fillColor: "transparent"
            PathMultiline {
                paths: { const o = []; for (let r = 0; r * 90 < b.height + 60; r++) for (let c = 0; c * 104 < b.width + 60; c++) o.push(Geo.close(Geo.hex(c * 104 + (r % 2) * 52, r * 90, 58))); return o }
            }
        }
    }
}
