import QtQuick
import QtQuick.Shapes
import qs
import "Geo.js" as Geo
// A box with two cut corners.
Shape {
    id: f
    property color stroke: Look.line
    property color fill: "transparent"
    property real line: 2
    property real corner: 14
    preferredRendererType: Shape.CurveRenderer
    ShapePath { strokeColor: f.stroke; strokeWidth: f.line; fillColor: f.fill; joinStyle: ShapePath.MiterJoin; PathPolyline { path: Geo.cut(0, 0, f.width, f.height, f.corner) } }
}
