import QtQuick
import qs.kit
import "Geo.js" as Geo
// The password screen, used by both the login and the lock.
// It only draws. The real check is done by PAM in lock.qml and by greetd in greeter.qml.
FocusScope {
    id: a
    property string title: "LOCKED"
    property string who: ""
    property string hint: ""
    property string note: ""              // a message from the password check
    property string mode: "rest"          // rest, think, yes, no
    property alias text: input.text
    signal submit(string secret)
    signal retype()                       // typing again after a refusal; the owner of "mode" goes back to rest
    signal key(int code)
    readonly property color tint: mode === "yes" ? Look.ok : mode === "no" ? Look.bad : Look.line
    readonly property bool tall: height > width
    focus: true

    Backdrop { anchors.fill: parent }
    Stripes { width: parent.width; height: 26 * page.scale; color: a.tint }
    Stripes { width: parent.width; height: 26 * page.scale; anchors.bottom: parent.bottom; color: a.tint }

    TextInput {
        id: input
        focus: true; opacity: 0; width: 1; height: 1
        echoMode: TextInput.Password; maximumLength: 512
        readOnly: a.mode === "think" || a.mode === "yes"
        onTextEdited: if (a.mode === "no") a.retype()        // never set mode here: that would cut the binding
        onAccepted: if (!readOnly && text.length) a.submit(text)
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) { text = ""; e.accepted = true }
            else if (e.key >= Qt.Key_F1 && e.key <= Qt.Key_F12 || e.key === Qt.Key_Tab) { a.key(e.key); e.accepted = true }
        }
    }
    MouseArea { anchors.fill: parent; onPressed: input.forceActiveFocus() }

    Item {
        id: page
        width: a.tall ? 1080 : 1920; height: a.tall ? 1920 : 1080
        anchors.centerIn: parent
        scale: Math.min(a.width / width, a.height / height)
        Word { x: 120; y: 60; size: 72; text: a.title; color: a.tint; font.family: Look.serif; font.weight: Font.Black }
        Clock { x: 120; y: 210; width: 690; height: Look.clock === "cells" ? 250 : 210; exact: true; color: a.mode === "no" ? Look.bad : Look.num }
        Word { x: 120; y: 486; size: 46; text: a.who.toUpperCase(); color: Look.ink; font.letterSpacing: 4 }
        Poly { points: Geo.cut(120, 570, 690, 100, 22); stroke: a.tint; line: 4; fill: Qt.alpha(Look.bg, 0.6) }
        Repeater {
            model: Math.min(10, input.text.length)
            Cell { required property int index; r: 22; x: 153 + index * 62; y: 598; mode: a.mode === "no" ? "bad" : a.mode === "yes" ? "ok" : "busy" }
        }
        Word {
            x: 120; y: 690; width: 800; elide: Text.ElideRight; size: 38; color: a.tint; font.letterSpacing: 4
            text: a.note !== "" ? a.note.toUpperCase() : a.mode === "think" ? "CHECKING" : a.mode === "yes" ? "WELCOME BACK" : a.mode === "no" ? "WRONG PASSWORD" : "PASSWORD"
        }
        Word { x: 120; y: 748; size: 24; opacity: 0.7; text: a.hint }
        Magi { x: a.tall ? 105 : 957; y: a.tall ? 900 : 180; mode: a.mode }
    }
    Rectangle {
        visible: a.mode === "yes" || a.mode === "no"
        width: parent.width; height: 170 * page.scale; y: parent.height * 0.76; color: a.tint
        Row {
            anchors.centerIn: parent; scale: page.scale; spacing: 70
            Word { size: 112; font.family: Look.serif; font.weight: Font.Black; color: Look.bg; text: a.mode === "yes" ? "承認" : "否決"; anchors.verticalCenter: parent.verticalCenter }
            Word { size: 92; font.letterSpacing: 6; font.weight: Font.Bold; color: Look.bg; text: a.mode === "yes" ? "ACCESS GRANTED" : "ACCESS DENIED"; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Crt { anchors.fill: parent }
}
