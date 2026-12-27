import QtQuick
import qs.kit
import "Geo.js" as Geo
// A status box with one Japanese state.
Item {
    id: t
    property string text: ""
    property color tint: Look.line
    width: 190; height: 58
    Poly { points: Geo.pts([0, 0, 190, 0, 190, 58, 0, 58]); stroke: t.tint; line: 3 }
    Title { text: t.text; size: t.text.length > 3 ? 32 : 38; color: t.tint; mid: 95; base: 42 }
}
