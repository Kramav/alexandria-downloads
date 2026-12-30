import QtQuick
import qs.kit
// The window: text on one side of it, the call on the other. V changes the side.
FocusScope {
    id: p
    property var talk
    property var app
    readonly property bool ready: talk.link === "ready"
    focus: true
    Keys.onPressed: e => {
        e.accepted = true;
        const k = e.key, text = p.ready && p.talk.part === "text";
        if (k === Qt.Key_Escape) p.app.open = false;
        else if (!p.ready) { if ((k === Qt.Key_Return || k === Qt.Key_Enter) && !e.isAutoRepeat) p.talk.help(); else e.accepted = false }
        else if (k === Qt.Key_M && !e.isAutoRepeat) p.talk.press("mute");
        else if (k === Qt.Key_D && !e.isAutoRepeat) p.talk.press("deaf");
        else if ((k === Qt.Key_V || k === Qt.Key_T) && !e.isAutoRepeat) p.talk.part = text ? "call" : p.talk.reads ? "text" : "call";
        else if (text && k === Qt.Key_Up) p.talk.choose(-1);
        else if (text && k === Qt.Key_Down) p.talk.choose(1);
        else if (text && k === Qt.Key_Left) p.talk.chooseServer(-1);
        else if (text && k === Qt.Key_Right) p.talk.chooseServer(1);
        else if (text && k === Qt.Key_R) p.talk.answer();
        else if (text && (k === Qt.Key_PageUp || k === Qt.Key_PageDown)) side.item.turn(k === Qt.Key_PageUp ? -1 : 1);
        else e.accepted = false;
    }
    Loader { id: side; anchors.fill: parent; active: p.ready; sourceComponent: p.talk.part === "call" ? call : text }
    Component { id: text; Messages { talk: p.talk; app: p.app } }
    Component { id: call; Call { talk: p.talk; app: p.app } }

    // ---- no link yet ----
    Item {
        visible: !p.ready; anchors.fill: parent
        readonly property var says: ({
            start: ["待機", "", "", ""],
            number: ["待機", "THIS WINDOW NEEDS ITS OWN NUMBER", "Discord allows it only for an application of your own. It takes about two minutes.", "Set it up"],
            closed: ["待機", "DISCORD IS NOT RUNNING", p.talk.note, "Start Discord"],
            ask: ["承認", "DISCORD ASKS FOR YOUR PERMISSION", "Answer in the Discord program. It asks once.", ""],
            refused: ["不能", "DISCORD SAID NO", p.talk.note, "Try again"]
        })[p.talk.link] || ["", "", "", ""]
        Title { mid: parent.width / 2; base: parent.height / 2 - 30; size: Math.min(150, parent.width / 4); text: Look.tr(parent.says[0]); color: p.talk.link === "refused" ? Look.alert : p.talk.link === "ask" ? Look.num : Look.line }
        Word { y: parent.height / 2 + 10; width: parent.width - 60; x: 30; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; size: 36; text: parent.says[1]; color: Look.ink }
        Word { y: parent.height / 2 + 66; width: Math.min(parent.width - 60, 760); x: (parent.width - width) / 2; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; size: 26; font.weight: Font.Medium; text: parent.says[2]; color: Look.line }
        Key { visible: parent.says[3] !== ""; x: (parent.width - width) / 2; y: parent.height / 2 + 200; press: "ENTER"; word: parent.says[3]; onClicked: p.talk.help() }
    }
}
