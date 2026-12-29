import QtQuick
import qs.kit
import "Geo.js" as Geo
// One large alarm: what happened, and the three answers. 1920 x 330; on a wider screen only the frame grows.
Item {
    id: f
    property var a: ({})
    property real wide: 1920
    property int count: 1                 // how many large alarms there are, and which one this is
    property int at: 0
    property int guard: 0                 // seconds in which Return still belongs to your program
    property real rest: 1                 // 1 to 0: the time until it minimizes itself
    property bool hush: false             // others see the screen: name no program
    signal did(string what)               // act, minimize or ignore
    readonly property bool acts: !!(a && a.act)
    readonly property string advice: !a ? "" : hush && a.act && a.act[0] === "close" ? "CLOSE THE PROGRAM" : a.advice || ""
    width: 1920; height: 330

    component Answer: Item {
        id: b
        property string press: ""
        property string word: ""
        property string what: ""
        property bool main: false         // the usual answer: filled, and it happens by itself when its line has run out
        property bool off: false          // the key does not work yet
        height: 52
        Rectangle { anchors.fill: parent; color: b.main ? Look.alert : Look.bg; border { color: Look.alert; width: 3 } }
        Rectangle {
            id: cap
            visible: b.press !== ""; x: 8; y: 8; width: name.width + 22; height: 36
            color: b.off ? "transparent" : b.main ? Look.bg : Look.line; border { color: b.off ? Look.bg : "transparent"; width: 2 }
            Word { id: name; text: b.press; size: 24; font.weight: Font.Bold; color: b.main && !b.off ? Look.alert : Look.bg; anchors.centerIn: parent }
        }
        Word {
            readonly property real from: cap.visible ? cap.x + cap.width : 8
            x: from + 8; width: b.width - from - 16; horizontalAlignment: Text.AlignHCenter; base: 36
            size: 27; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 16; elide: Text.ElideRight
            text: b.word; font.weight: b.main ? Font.Bold : Font.DemiBold; color: b.main ? Look.bg : Look.ink
        }
        Rectangle { visible: b.main; y: 57; height: 5; width: b.width * f.rest; color: Look.alert }
        MouseArea { anchors.fill: parent; enabled: b.what !== ""; onClicked: f.did(b.what) }
    }

    Rectangle { x: (1920 - f.wide) / 2; width: f.wide; height: 330; color: Qt.alpha(Look.bg, 0.97) }
    Stripes { x: (1920 - f.wide) / 2; width: f.wide; height: 30; color: Look.alert; move: false }
    Stripes { x: (1920 - f.wide) / 2; y: 300; width: f.wide; height: 30; color: Look.alert; move: false }
    Title { text: Look.tr("警報"); size: 180; color: Look.alert; mid: 290; base: 225 }
    Repeater {      // one small hexagon for each large alarm
        model: f.count > 1 ? f.count : 0
        Poly { required property int index; points: Geo.hex(290 + (index - (f.count - 1) / 2) * 36, 270, 13); stroke: Look.alert; line: 3; fill: index === f.at ? Look.alert : Look.bg }
    }
    Word { text: f.a ? f.a.title || f.a.text || "" : ""; x: 520; width: 560; base: 130; size: 84; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 40; elide: Text.ElideRight; font.letterSpacing: 4; font.weight: Font.Bold; color: Look.ink }
    Word { text: "CODE: " + (f.a ? f.a.code || "" : "") + "  " + (f.a ? f.a.unit || "" : ""); x: 520; width: 560; base: 186; size: 44; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 24; font.letterSpacing: 3; font.weight: Font.Bold; color: Look.alert }
    Repeater {
        model: [["FILE", f.a ? f.a.file || "" : ""], ["EX_MODE", "ALARM"], ["PRIORITY", f.a ? f.a.level || "2" : "2"]]
        Word { required property int index; required property var modelData; x: 560; width: 510; elide: Text.ElideRight; base: 224 + index * 32; size: 25; font.letterSpacing: 4; color: Look.alert; text: modelData[0] + " : " + String(modelData[1]).toUpperCase() }
    }
    Answer { visible: f.advice !== ""; x: 1100; y: 100; width: 690; press: f.acts ? "SUPER+A" : ""; what: f.acts ? "act" : ""; word: f.advice }
    Answer { x: 1100; y: 166; width: 339; main: true; off: f.guard > 0; press: f.guard > 0 ? "RETURN IN " + f.guard : "RETURN"; what: "minimize"; word: "MINIMIZE" }
    Answer { x: 1451; y: 166; width: 339; press: "SUPER+I"; what: "ignore"; word: "IGNORE" }
}
