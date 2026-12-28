import QtQuick
import QtQuick.Shapes
import qs
// What stands on a stone: the name, the number, two lines, SELECTED. All red, drawn once.
Item {
    id: l
    property string number: "01"
    property var lines: []
    property bool chosen: false
    width: 320; height: 1020
    readonly property var digits: ["M8 14Q8 8 14 8H38Q44 8 44 14V78Q44 84 38 84H14Q8 84 8 78ZM17 66L35 26", "M14 20L28 8V84", "M8 24V14Q8 8 14 8H38Q44 8 44 14V34Q44 40 39 44L8 70V84H46",
        "M8 8H38Q44 8 44 14V38Q44 45 38 45H20M38 45Q44 45 44 52V78Q44 84 38 84H8", "M12 8V50H46M36 28V86", "M44 8H8V42H38Q44 42 44 48V78Q44 84 38 84H8",
        "M42 8H14Q8 8 8 14V78Q8 84 14 84H38Q44 84 44 78V48Q44 42 38 42H8", "M6 8H44V22L22 84"]
    component Line: Shape {
        id: s
        property string path: ""
        property real pen: 7
        preferredRendererType: Shape.CurveRenderer
        ShapePath { strokeColor: Look.red; strokeWidth: s.pen; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.SquareCap; PathSvg { path: s.path } }
    }
    Line {      // SEELE, in our own angular letters
        x: 58; y: 70; transform: Scale { xScale: 0.97; yScale: 0.66 }
        path: "M31 0H2V15L30 25V40H0 M45 0V40M45 0H75M45 20H69M45 40H75 M90 0V40M90 0H120M90 20H114M90 40H120 M135 0V40H165 M180 0V40M180 0H210M180 20H204M180 40H210"
    }
    Repeater {
        model: l.number.split("")
        Line { required property int index; required property string modelData; x: 76 + index * 91; y: 120; pen: 11; transform: Scale { xScale: 1.478; yScale: 1.478 } path: l.digits[+modelData] }
    }
    // The longer line sets one size for both, from 48 down to 27. Below that, the name gets shorter. Never squeezed.
    TextMetrics { id: a; font: probe.font; text: l.lines[0] || "" }
    TextMetrics { id: b; font: probe.font; text: l.lines[1] || "" }
    Text { id: probe; visible: false; font.family: Look.wide; font.weight: Font.Bold; font.variableAxes: ({ "wdth": 125 }); font.pixelSize: 48 }
    readonly property real size: Math.max(27, Math.floor(Math.min(48, 48 * 284 / Math.max(1, a.advanceWidth, b.advanceWidth))))
    component Name: Text {
        width: 292; x: 14; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; textFormat: Text.PlainText
        font.family: Look.wide; font.weight: Font.Bold; font.variableAxes: ({ "wdth": 125 }); color: Look.hot
        renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality
    }
    Column {
        y: 270
        Name { text: l.lines[0] || ""; font.pixelSize: l.size }
        Name { text: l.lines[1] || ""; visible: text !== ""; font.pixelSize: l.size }
        Item { width: 1; height: 12 }
        Name { text: "SELECTED"; visible: l.chosen; font.pixelSize: 26 }
    }
}
