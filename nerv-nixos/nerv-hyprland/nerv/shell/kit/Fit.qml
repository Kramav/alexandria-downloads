import QtQuick
import qs.kit
// Text whose digits fill the whole box: tall, and squeezed or stretched to the width.
Item {
    id: f
    property alias text: t.text
    property alias color: t.color
    Text {
        id: t
        font.family: Look.serif; font.weight: Font.Black; font.pixelSize: f.height * 1.33
        renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality
        y: f.height - baselineOffset
        transform: Scale { xScale: t.implicitWidth > 0 ? f.width / t.implicitWidth : 1 }
    }
}
