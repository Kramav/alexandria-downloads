import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// One outlined, filled or striped shape.
Shape {
    id: s
    property var points: []
    property color stroke: "transparent"
    property color fill: "transparent"
    property color stripe: "transparent"
    property real line: 2
    property real step: 16
    preferredRendererType: Shape.CurveRenderer
    ShapePath { strokeColor: "transparent"; fillColor: s.fill; PathPolyline { path: Geo.close(s.points) } }
    ShapePath {
        strokeColor: s.stripe; strokeWidth: s.step * 0.36; fillColor: "transparent"; capStyle: ShapePath.FlatCap
        PathMultiline { paths: s.stripe.a > 0 ? Geo.hatch(s.points, s.step) : [] }
    }
    ShapePath { strokeColor: s.stroke; strokeWidth: s.line; fillColor: "transparent"; joinStyle: ShapePath.MiterJoin; PathPolyline { path: Geo.close(s.points) } }
}
