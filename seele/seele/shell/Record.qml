import QtQuick
import qs
// The left side: NERV writes down what SEELE says. It stands where the wall of NERV has its list of programs.
Item {
    id: r
    property string kanji: ""
    property string title: "SEELE"
    property string under: ""
    property var rows: []             // [[name, value, dark, on the page], ...]
    property var facts: []            // [[question, answer], ...] of a call with nothing to tell
    property int pick: -1
    property string more: ""
    property string says: ""
    property string who: ""
    property string look: ""
    property real strength: 1         // of the sentence
    property var keys: []
    property real head: 92
    property real low: 1162           // the last line of the keys
    readonly property int lines: Math.max(rows.length, facts.length, 1)
    width: 830
    component Line: Rectangle { width: 790; height: 1.2; color: Look.line; opacity: 0.9 }
    Word { x: 20; base: r.head + 62; size: text.length > 2 ? 80 : 104; font.family: Look.kanji; font.weight: Font.Black; text: r.kanji }
    Word { x: 300; base: r.head + 58; size: 60; width: 490; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 30; font.family: Look.kanji; font.weight: Font.Black; text: r.title }
    Mono { x: 300; base: r.head + 96; width: 490; elide: Text.ElideRight; text: r.under; color: Look.ink }
    Line { y: r.head + 110 }
    Repeater {
        model: r.rows.length
        Item {
            id: row
            required property int index
            readonly property var d: r.rows[index] || ["", "", false, false]
            readonly property bool on: index === r.pick
            visible: d[3]; y: r.head + 134 + index * 44; width: 790; height: 40; opacity: d[2] && !on ? 0.6 : 1
            Rectangle { anchors.fill: parent; color: Look.line; visible: row.on }
            Mono { x: 20; base: 28; text: "0" + (row.index + 2); color: row.on ? Look.ground : Look.red; font.weight: Font.DemiBold }
            Mono { x: 300; base: 28; width: 460 - value.width; elide: Text.ElideRight; text: row.d[0]; color: row.on ? Look.ground : Look.ink; font.weight: row.on ? Font.DemiBold : Font.Normal }
            Mono { id: value; x: 774 - width; base: 28; text: row.d[1]; color: row.on ? Look.ground : row.d[2] ? Look.ink : Look.hot }
        }
    }
    Repeater {
        model: r.facts.length
        Item { required property int index; y: r.head + 134 + index * 44; width: 790; Mono { x: 300; base: 28; text: r.facts[index][0]; color: Look.ink } Mono { x: 774 - width; base: 28; text: r.facts[index][1]; color: Look.ok } }
    }
    Mono { visible: r.more !== ""; x: 300; base: r.head + 134 + r.lines * 44 + 26; size: 20; text: r.more; opacity: 0.85 }
    Column {
        x: 20; y: r.head + 134 + r.lines * 44 + (r.more !== "" ? 62 : 36); width: 760; spacing: 10; opacity: r.strength
        component Said: Text { width: 760; wrapMode: Text.Wrap; textFormat: Text.PlainText; font.family: Look.wide; font.weight: Font.Medium; font.pixelSize: 34; lineHeight: 1.1; color: Look.ink; renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality }
        Said { text: r.says; visible: text !== "" }
        Said { text: r.who; visible: text !== ""; color: Look.num }
        Item { visible: r.look !== ""; width: 760; height: 40; Mono { y: 8; text: "LOOK"; opacity: 0.85 } Mono { x: 130; y: 8; width: 630; elide: Text.ElideRight; text: r.look; color: Look.ok } }
    }
    Repeater {
        model: r.keys.length
        Item { required property int index; y: r.low - (r.keys.length - 1 - index) * 34; Mono { x: 20; base: 0; text: r.keys[index][0]; color: Look.num } Mono { x: 180; base: 0; text: r.keys[index][1]; opacity: 0.85 } }
    }
}
