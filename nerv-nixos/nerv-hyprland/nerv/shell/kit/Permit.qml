import QtQuick
import Quickshell
import qs.kit
import "Geo.js" as Geo
// A program wants the rights of the administrator. polkit asks and checks; this page only passes your password on.
FocusScope {
    id: p
    property var flow: null               // the question, from Quickshell.Services.Polkit
    readonly property bool asks: !!flow && flow.isResponseRequired
    readonly property string who: { const i = flow ? flow.selectedIdentity : null; return i ? "" + (i.string || i.displayName || "") : "" }
    focus: true
    Component.onCompleted: { input.forceActiveFocus(); if (Look.motion) come.start(); else col.x = 0 }
    Rectangle { y: 44; width: parent.width; height: parent.height - 44; color: "black"; opacity: 0.82; MouseArea { anchors.fill: parent; onPressed: input.forceActiveFocus() } }
    TextInput {
        id: input
        focus: true; opacity: 0; width: 1; height: 1; echoMode: TextInput.Password; maximumLength: 512; readOnly: !p.asks
        onAccepted: if (p.asks) { const secret = text; text = ""; p.flow.submit(secret) }
        Keys.onEscapePressed: if (p.flow) p.flow.cancelAuthenticationRequest()
    }
    Page {
        id: page
        anchors.fill: parent
        Item {
            id: col
            x: -830; width: 830; height: page.high
            NumberAnimation { id: come; target: col; property: "x"; from: -830; to: 0; duration: 220; easing.type: Easing.OutCubic }
            Rectangle { y: page.roof; width: 830; height: page.high - page.roof; color: Look.bg }
            Rectangle { x: 830; y: page.roof; width: 1.2; height: page.high - page.roof; color: Look.line; opacity: 0.9 }
            Title { x: 300; base: page.head + 58; size: 60; text: "PERMISSION"; color: Look.num }
            Rule { y: page.field; width: 790 }
            Rule { y: page.field + 76; width: 790 }
            Repeater {
                model: p.flow && p.flow.responseVisible ? 0 : Math.min(10, input.text.length)
                Poly { required property int index; points: Geo.hex(318 + index * 46, page.field + 38, 17); fill: Look.line }
            }
            Mono { visible: !!p.flow && p.flow.responseVisible; x: 300; base: page.field + 46; text: input.text; color: Look.ink }
            Rectangle {
                visible: p.asks && blink.on; x: 300 + (p.flow && p.flow.responseVisible ? input.text.length * 14.4 : Math.min(10, input.text.length) * 46); y: page.field + 20; width: 3; height: 36; color: Look.line
                Timer { id: blink; property bool on: true; interval: 600; repeat: true; running: Look.motion; onTriggered: on = !on }
            }
            Column {
                x: 300; y: page.field + 100; width: 480; spacing: 12
                Mono { width: 480; wrapMode: Text.Wrap; text: p.flow ? p.flow.message : ""; color: Look.ink }
                Mono { width: 480; wrapMode: Text.WrapAnywhere; size: 18; text: p.flow ? p.flow.actionId : ""; opacity: 0.85 }
                Mono { width: 480; elide: Text.ElideRight; text: "PASSWORD OF " + p.who.toUpperCase(); color: Look.num }
                Mono { width: 480; wrapMode: Text.Wrap; visible: text !== ""; color: Look.bad; text: !p.flow ? "" : p.flow.supplementaryMessage ? p.flow.supplementaryMessage.toUpperCase() : p.flow.failed ? "WRONG PASSWORD" : !p.asks ? "CHECKING" : "" }
                Item { width: 1; height: 16 }
                Mono { text: "ENTER  allow     ESC  refuse"; opacity: 0.85 }
            }
        }
    }
}
