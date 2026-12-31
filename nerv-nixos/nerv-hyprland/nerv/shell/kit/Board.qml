import QtQuick
import qs.kit
// The frame of a window with pages, such as Scan and Listen: a title, the page, a column of facts at the right, one line of advice and the keys.
Item {
    id: b
    property string title: ""
    property string note: ""
    property string advice: ""
    property color tone: Look.line            // of the line above the advice
    property var keys: []                     // [["ENTER", "Start"], ...]
    signal press(string cap)
    default property alias page: main.data
    property alias facts: side.data
    readonly property bool narrow: width < 1050
    readonly property real sw: narrow ? 0 : 440           // the column of facts
    readonly property real mw: width - sw - 72            // the width of a page
    readonly property real mh: foot.y - 92                // its height
    readonly property alias inner: main
    Title { x: 36; base: 56; size: 36; width: Math.min(implicitWidth, b.mw - about.width - 30); elide: Text.ElideRight; text: b.title; color: Look.num }
    Mono { id: about; x: 36 + b.mw - width; base: 54; size: 19; text: b.note }
    Rule { x: 36; y: 72; width: b.mw; opacity: 0.7 }
    Item { id: main; x: 36; y: 92; width: b.mw; height: b.mh; clip: true }
    Rectangle { visible: !b.narrow; x: b.width - b.sw; y: 20; width: 1.2; height: b.height - 40; color: Look.line; opacity: 0.6 }
    Item { id: side; visible: !b.narrow; x: b.width - b.sw + 28; y: 28; width: b.sw - 60; height: b.height - 56; clip: true }
    Item {
        id: foot
        y: b.height - height; width: b.width - b.sw; height: caps.height + (b.advice ? 84 : 44)
        Rectangle { width: parent.width; height: 1.6; color: b.tone; opacity: b.tone === Look.line ? 0.5 : 1 }
        Word { visible: b.advice !== ""; x: 36; y: 16; width: b.mw; elide: Text.ElideRight; size: 24; font.weight: Font.Medium; text: b.advice; color: b.tone === Look.line ? Look.ink : b.tone }
        Flow {
            id: caps
            x: 36; y: b.advice ? 58 : 20; width: b.mw; spacing: 26
            Repeater { model: b.keys; Key { required property var modelData; cap: 0; tall: 32; press: modelData[0]; word: modelData[1]; onClicked: b.press(modelData[0]) } }
        }
    }
}
