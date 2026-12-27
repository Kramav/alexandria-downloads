import QtQuick
import qs.kit
Text {
    property real size: 24
    color: Look.line
    font.family: Look.narrow; font.pixelSize: size; font.weight: Font.DemiBold
    renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality
}
