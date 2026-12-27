import QtQuick
import QtQuick.Shapes
import qs.kit
import "Geo.js" as Geo
// Curves over the last 60 seconds, newest on the right. A value is 0 to 1, or null for "not known".
Item {
    id: g
    property var curves: []               // [{ data: [...], color, dashed }, ...]
    property int columns: 24
    property int rows: 4
    property bool frame: true
    clip: true
    function path(d) {
        const out = [], n = d.length - 1; let run = [];
        for (let i = 0; i <= n; i++) {
            if (d[i] === null || d[i] === undefined) { if (run.length > 1) out.push(run); run = []; continue }
            run.push(Qt.point(width * i / n, 2 + (height - 4) * (1 - Math.max(0, Math.min(1, d[i])))));
        }
        if (run.length > 1) out.push(run);
        return out;
    }
    Repeater {
        model: g.frame ? g.columns + 1 : 0
        Rectangle { required property int index; x: Math.min(g.width - 1, g.width * index / g.columns); width: 1; height: g.height; color: Look.line; opacity: index % 4 ? 0.1 : 0.24 }
    }
    Repeater {
        model: g.frame ? g.rows + 1 : 0
        Rectangle { required property int index; y: Math.min(g.height - 1, g.height * index / g.rows); width: g.width; height: 1; color: Look.line; opacity: index === g.rows ? 0.6 : 0.13 }
    }
    Repeater {
        model: g.curves.length
        Shape {
            id: s
            required property int index
            readonly property var c: g.curves[index] || ({ data: [], color: Look.line })
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: s.c.color; strokeWidth: 3; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin
                strokeStyle: s.c.dashed ? ShapePath.DashLine : ShapePath.SolidLine; dashPattern: [5, 2.5]
                PathMultiline { paths: g.path(s.c.data) }
            }
        }
    }
}
