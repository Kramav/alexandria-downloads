import QtQuick
import qs.kit
// One line to type in. The page gets every key that the line does not use.
Item {
    id: f
    property alias text: input.text
    property alias hint: ghost.text
    property alias count: tail.text
    readonly property bool live: input.activeFocus
    property bool mono: false
    property color tint: Look.line
    signal typed()
    function take() { input.forceActiveFocus(); input.cursorPosition = input.length }
    function all() { take(); input.selectAll() }
    width: parent ? parent.width : 0; height: 54
    Rectangle { anchors.fill: parent; color: "transparent"; border { width: 1.6; color: f.tint } opacity: input.activeFocus ? 1 : 0.5 }
    TextInput {
        id: input
        x: 18; width: parent.width - tail.width - 48; height: parent.height; clip: true; verticalAlignment: TextInput.AlignVCenter
        font.family: f.mono ? "IBM Plex Mono" : Look.narrow; font.pixelSize: f.mono ? 22 : 29; font.weight: Font.Medium
        color: Look.ink; selectionColor: Look.num; selectedTextColor: Look.bg; maximumLength: 400
        cursorDelegate: Rectangle { width: 11; color: Look.num; visible: input.activeFocus }
        onTextEdited: f.typed()
    }
    Word { id: ghost; x: 34; anchors.verticalCenter: parent.verticalCenter; visible: input.text === ""; size: 26; font.weight: Font.Medium; opacity: 0.6 }
    Word { id: tail; x: parent.width - width - 18; anchors.verticalCenter: parent.verticalCenter; size: 23; font.weight: Font.Medium; opacity: 0.85 }
}
