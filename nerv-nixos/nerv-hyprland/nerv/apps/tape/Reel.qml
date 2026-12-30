import QtQuick
import qs.kit
// One reel: the tape on it, and the hub with its six teeth.
Item {
    id: r
    property real pack: 100               // radius of the tape on the reel. As large as the hub: empty
    property real hub: 60
    property real turn: 0
    property bool hollow: false
    property color tint: Look.line
    component Ring: Rectangle { property real far: 10; x: -far; y: -far; width: 2 * far; height: 2 * far; radius: far; color: "transparent"; antialiasing: true; border { width: 1.4; color: r.tint } }
    Ring { visible: !r.hollow && r.pack > r.hub + 1; far: r.pack; color: Qt.alpha(r.tint, 0.13) }
    Repeater {      // the layers of the tape: they stand still in the pack, so more of them show when it grows
        model: 9
        Ring { required property int index; readonly property real at: r.hub + (index + 1) * r.hub * 0.31; visible: !r.hollow && at < r.pack - 3; far: at; opacity: 0.28; border.width: 1 }
    }
    Ring { far: r.hub; color: Look.bg; border.width: 2 }
    Item {
        rotation: r.turn
        Ring { far: r.hub * 0.6; border.width: 1.4 }
        Repeater { model: 6; Item { required property int index; rotation: index * 60; Rectangle { x: -r.hub * 0.05; y: -r.hub * 0.6; width: r.hub * 0.1; height: r.hub * 0.2; color: r.tint; antialiasing: true } } }
        Rectangle { x: -r.hub * 0.13; y: -r.hub * 0.97; width: r.hub * 0.26; height: r.hub * 0.2; color: r.tint; opacity: 0.8; antialiasing: true }       // the clamp that holds the end of the tape
    }
}
