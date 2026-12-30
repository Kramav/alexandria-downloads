import QtQuick
import qs.kit
Text {
    property real size: 24
    property real base: NaN         // the line the letters stand on, instead of y
    property real mid: NaN          // the middle, instead of x
    textFormat: Text.PlainText      // a name is never read as a picture or a link
    color: Look.line
    y: isNaN(base) ? 0 : base - baselineOffset
    x: isNaN(mid) ? 0 : mid - width / 2
    font.family: Look.narrow; font.pixelSize: size; font.weight: Font.DemiBold
    renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality
}
