import QtQuick
import qs.kit
// What the keys do now.
Flow {
    id: k
    property var ai
    property var app
    property bool empty: false
    property real most: 500
    width: most; spacing: 18
    component Press: Row { id: p; property string cap; property string word; spacing: 9; Mono { base: 26; size: 18; font.weight: Font.DemiBold; text: p.cap; color: Look.num } Word { base: 26; size: 23; font.weight: Font.Medium; text: p.word; color: Look.ink } }
    Press { cap: "CTRL N"; word: "New" }
    Press { cap: "CTRL 1-9"; word: "Change talk"; visible: k.ai.talks.length > 1 }
    Press { cap: "CTRL M"; word: "Model" }
    Press { cap: "CTRL O"; word: "Folder"; visible: k.empty }
    Press { cap: "ESC"; word: k.ai.ask ? "Refuse" : k.ai.state === "works" ? "Stop" : "Hide" }
}
