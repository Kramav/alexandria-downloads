import QtQuick
import QtQuick.Effects
import qs
import "Geo.js" as Geo
// One stone in the room. view: the camera. place: [x, z, degrees].
Item {
    id: s
    property var view
    property real high: 1020        // of the slab
    property real drop: 60          // how far down the letters begin
    property var place: [0, -1500, 0]
    property string number: "01"
    property var lines: []
    property bool chosen: false
    property real solid: 0          // the stone
    property real light: 0          // the lamp at its foot
    property real words: 0
    property bool glow: false
    visible: solid > 0 || light > 0 || words > 0
    readonly property var front: Geo.face(place, "front")
    component Face: Item {
        id: f
        property var plane: s.front
        transform: Matrix4x4 { matrix: Geo.matrix(s.view, f.plane) }
    }
    Face {      // light on the floor
        plane: Geo.face(s.place, "floor"); opacity: s.light
        RectangularShadow { x: -200; y: -90; width: 400; height: 180; radius: 90; blur: 170; spread: 0; color: Qt.alpha(Look.violet, 0.75) }
    }
    Repeater {
        model: ["left", "right"]
        Face {
            required property string modelData
            plane: Geo.face(s.place, modelData); visible: Geo.seen(s.view, plane); opacity: s.solid
            Rectangle { x: 0; y: -s.high; width: Geo.DEEP; height: s.high; antialiasing: true; gradient: Gradient { GradientStop { position: 0; color: "#5b4e97" } GradientStop { position: 1; color: "#5b4e97" } } }
        }
    }
    Face {
        opacity: s.solid
        Rectangle {
            x: -Geo.WIDE / 2; y: -s.high; width: Geo.WIDE; height: s.high; antialiasing: true
            gradient: Gradient { GradientStop { position: 0; color: "#1d1836" } GradientStop { position: 0.62; color: "#1a1530" } GradientStop { position: 1; color: "#2f2760" } }
        }
    }
    Face {
        opacity: s.light
        RectangularShadow { x: -160; y: -7; width: 320; height: 14; radius: 7; blur: 90; spread: 14; color: Qt.alpha(Look.violet, 0.8) }
        RectangularShadow { x: -160; y: -7; width: 320; height: 14; radius: 7; blur: 28; spread: 5; color: "#a79bff" }
        Rectangle { x: -160; y: -4; width: 320; height: 8; radius: 4; color: Look.lamp; antialiasing: true }
    }
    Face {
        opacity: s.words
        MultiEffect { source: letters; x: -160; y: -s.high + s.drop; width: 320; height: 500; visible: s.glow; autoPaddingEnabled: false; blurEnabled: true; blur: 0.5; blurMax: 32; brightness: 0.1 }
        // First drawn flat, at double size: thin curves do not survive the camera.
        Letters { id: letters; layer.enabled: true; layer.smooth: true; layer.mipmap: true; layer.textureSize: Qt.size(640, 1000); x: -160; y: -s.high + s.drop; number: s.number; lines: s.lines; chosen: s.chosen }
    }
}
