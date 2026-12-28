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
    property string secret: ""
    property string note: ""
    property string shown: ""          // what the page really draws; the tests compare it with mode
    readonly property double since: Date.now()

    PamContext {
        id: pam
        config: "nerv-lock"
        onPamMessage: { if (responseRequired) { respond(root.secret); root.secret = "" } else if (messageIsError) root.note = message }
        onCompleted: result => trial.answer(result === PamResult.Success)
        onError: trial.answer(false)
    }
    Trial {
        id: trial
        onRefused: root.typed = ""
        onOpened: { lock.locked = false; quit.start() }
        onModeChanged: if (mode === "rest") root.note = ""
    }
    Timer { id: quit; interval: 200; onTriggered: Qt.quit() }

    WlSessionLock {
        id: lock
        locked: true
        WlSessionLockSurface {
            color: Look.bg
            Auth {
                id: page
                anchors.fill: parent
                title: mode === "yes" && settled ? "UNLOCKED" : "LOCKED"
                who: Quickshell.env("USER") || "user"
                hint: "Enter: check     Esc: clear"
                mode: trial.mode; note: root.note; tries: trial.tries; reel: trial.reel; need: trial.need; verdict: trial.verdict; whole: trial.whole
                onModeChanged: root.shown = mode
                Component.onCompleted: root.shown = mode
                onTextChanged: root.typed = text
                onRetype: trial.retype()
                onSubmit: s => {
                    if (trial.mode !== "rest" && trial.mode !== "no") return;
                    root.note = ""; root.secret = s;
                    trial.ask(["PASSWORD SENT", "WRONG TRIES: " + trial.tries, lock.secure ? "SCREEN HELD" : "SCREEN NOT HELD YET",
                               "RULES: NERV-LOCK", "LOCKED FOR " + trial.ago(Date.now() - root.since), "SCREENS: " + Quickshell.screens.length]);
                    pam.start();
                }
                Connections { target: root; function onTypedChanged() { if (page.text !== root.typed) page.text = root.typed } }
            }
        }
    }
    IpcHandler { target: "lock"; function state(): string { return JSON.stringify({ secure: lock.secure, mode: trial.mode, shown: root.shown, tries: trial.tries, need: trial.need, reel: trial.reel, look: Look.look, clock: Look.clock }) } }
}
