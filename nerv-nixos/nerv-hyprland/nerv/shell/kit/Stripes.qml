import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// Warning stripes that slide slowly.
Item {
    id: s
    property color color: Look.line
    property bool move: true
    clip: true
    Shape {
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: s.color; strokeColor: "transparent"
            PathMultiline {
                paths: { const o = [], h = s.height; for (let x = -h; x < s.width + 60; x += 60) o.push(Geo.pts([x, h, x + h, 0, x + h + 30, 0, x + 30, h, x, h])); return o }
            }
        }
        NumberAnimation on x { from: 0; to: -60; duration: 2000; loops: Animation.Infinite; running: s.move && Look.motion && s.visible }
    }
}
