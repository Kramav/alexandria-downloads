import QtQuick
import QtQuick.Effects
import qs.kit
// The logo (nerv.logo). The file holds a white shape, or the picture in its own colors. No file: nothing shows.
Item {
    id: l
    property color color: Look.line
    Image {
        id: pic
        anchors.fill: parent
        source: Look.logo; sourceSize: Qt.size(600, 600)
        fillMode: Image.PreserveAspectFit; mipmap: true
        visible: !Look.logoTinted
    }
    MultiEffect { anchors.fill: parent; source: pic; visible: Look.logoTinted && pic.status === Image.Ready; colorization: 1; colorizationColor: l.color }
}
