import QtQuick
import qs
Text {
    property real size: 26
    color: Look.line
    font.family: Look.narrow; font.pixelSize: size; font.weight: Font.DemiBold
    textFormat: Text.PlainText
    renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality
}
