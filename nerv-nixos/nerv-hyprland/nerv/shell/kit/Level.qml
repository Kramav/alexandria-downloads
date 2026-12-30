import QtQuick
import qs.kit
// Volume or brightness: one bar out of the right edge, for a moment after the last key.
Item {
    id: l
    property string what: ""              // VOLUME, MICROPHONE or BRIGHTNESS
    property int level: 0
    property bool mute: false
    property bool shown: false
    width: 420; height: 150
    Item {
        width: 420; height: 150
        x: l.shown ? 0 : 420
        Behavior on x { enabled: Look.motion; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; color: Look.bg }
        Rule { width: 420 }
        Rule { y: 149; width: 420 }
        Mono { x: 30; base: 48; text: l.what }
        Word { x: 396 - width; base: 78; size: 80; font.weight: Font.Medium; text: l.mute ? "OFF" : l.level; color: Look.num }
        Rectangle { x: 30; y: 104; width: 390; height: 14; color: Look.line; opacity: 0.2 }
        Rectangle { x: 420 - width; y: 104; width: 390 * Math.min(1, l.level / 100); height: 14; color: Look.line; opacity: l.mute ? 0.4 : 1 }
    }
}
