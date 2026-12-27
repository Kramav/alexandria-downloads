import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs.kit

// The lock screen. PAM decides; the MAGI vote is only a picture.
// If this program stops for any reason, Hyprland keeps the session locked and nerv-lock starts hyprlock.
ShellRoot {
    id: root
    property string typed: ""
    property string mode: "rest"
    property string secret: ""
    property string note: ""
    property bool good: false
    property int tries: 0
    signal leave()
    property string shown: ""          // what the page really draws; the tests compare it with mode

    PamContext {
        id: pam
        config: "nerv-lock"
        onPamMessage: { if (responseRequired) { respond(root.secret); root.secret = "" } else if (messageIsError) root.note = message }
        onCompleted: result => { root.good = result === PamResult.Success; vote.restart() }
        onError: { root.good = false; vote.restart() }
    }
    // A short vote, also when PAM answers at once.
    Timer {
        id: vote; interval: Look.motion ? 700 : 1
        onTriggered: {
            root.mode = root.good ? "yes" : "no";
            if (root.good) open.start(); else { root.tries++; root.typed = ""; rest.restart() }
        }
    }
    Timer { id: rest; interval: 2500; onTriggered: if (root.mode === "no") { root.mode = "rest"; root.note = "" } }
    Timer { id: open; interval: Look.motion ? 700 : 1; onTriggered: { root.leave(); glide.start() } }
    Timer { id: glide; interval: Look.motion ? 720 : 1; onTriggered: { lock.locked = false; quit.start() } }
    Timer { id: quit; interval: 200; onTriggered: Qt.quit() }

    WlSessionLock {
        id: lock
        locked: true
        WlSessionLockSurface {
            color: Look.bg
            Auth {
                id: page
                anchors.fill: parent
                title: root.mode === "yes" ? "UNLOCKED" : "LOCKED"
                who: Quickshell.env("USER") || "user"
                hint: "Enter: check     Esc: clear"
                mode: root.mode; note: root.note; tries: root.tries
                onModeChanged: root.shown = mode
                Component.onCompleted: root.shown = mode
                onTextChanged: root.typed = text
                onRetype: { rest.stop(); root.mode = "rest"; root.note = "" }
                onSubmit: s => { root.note = ""; root.secret = s; root.mode = "think"; pam.start() }
                Connections { target: root; function onLeave() { page.leave() } function onTypedChanged() { if (page.text !== root.typed) page.text = root.typed } }
            }
        }
    }
    IpcHandler { target: "lock"; function state(): string { return JSON.stringify({ secure: lock.secure, mode: root.mode, shown: root.shown, look: Look.look, clock: Look.clock }) } }
}
