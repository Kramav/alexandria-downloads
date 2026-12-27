import QtQuick
import qs.kit
// Text whose digits are as tall as the box and squeezed to its width. Never stretched: the letters stay narrow.
Item {
    id: f
    property alias text: t.text
    property alias color: t.color
    Text {
        id: t
        font.family: Look.serif; font.weight: Font.Black; font.pixelSize: f.height * 1.33
        renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality
        y: f.height - baselineOffset
        transform: Scale { xScale: t.implicitWidth > 0 ? Math.min(0.8, f.width / t.implicitWidth) : 1 }
    }
}
