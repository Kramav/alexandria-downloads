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
    property bool caps: false
    property string layout: ""
    readonly property double since: Date.now()
    readonly property bool byHand: Quickshell.env("NERV_LOCK_WHY") !== "away"
    // By hand: 4.5 seconds. By itself: the longer nobody was here, the longer the show.
    function time() { const gone = Date.now() - since; return byHand ? 4500 : gone < 300000 ? 2500 : gone < 3600000 ? 4500 : 7500 }
    Facts { id: facts }
    onTypedChanged: if (typed.length === 1) facts.ask()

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
                mode: trial.mode; note: root.note; tries: trial.tries; reel: trial.reel; need: trial.need; verdict: trial.verdict; whole: trial.whole; pace: trial.pace; order: trial.order
                onModeChanged: root.shown = mode
                Component.onCompleted: root.shown = mode
                onCapsChanged: root.caps = caps
                onLayoutChanged: root.layout = layout
                onTextChanged: root.typed = text
                onRetype: trial.retype()
                onSubmit: s => {
                    if (trial.mode !== "rest" && trial.mode !== "no") return;
                    root.note = ""; root.secret = s;
                    trial.ask({ rules: "NERV-LOCK", user: who, by: root.byHand ? "LOCKED BY HAND" : "LOCKED BY ITSELF", since: root.since, layout: layout, caps: caps,
                                screens: Quickshell.screens.length, held: lock.secure, before: facts.before, now: facts.now }, root.time());
                    pam.start();
                }
                Connections { target: root; function onTypedChanged() { if (page.text !== root.typed) page.text = root.typed } }
            }
        }
    }
    IpcHandler { target: "lock"; function state(): string { return JSON.stringify({ secure: lock.secure, mode: trial.mode, shown: root.shown, tries: trial.tries, need: trial.need, whole: trial.whole, order: trial.order, reel: trial.reel, look: Look.look, clock: Look.clock, caps: root.caps, layout: root.layout }) } }
}
