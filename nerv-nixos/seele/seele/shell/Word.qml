import QtQuick
import qs
Text {
    property real size: 24
    property real base: NaN         // the line the letters stand on, instead of y
    color: Look.line
    font.family: Look.narrow; font.pixelSize: size; font.weight: Font.DemiBold
    y: isNaN(base) ? 0 : base - baselineOffset
    textFormat: Text.PlainText
    renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality
}
