import QtQuick
import Quickshell
import Quickshell.Services.Greetd
import qs.kit

// The login screen. greetd checks the password. Exit codes: 0 = logged in, 3 = the user asked for the text login.
ShellRoot {
    id: root
    readonly property var users: (Quickshell.env("NERV_USERS") || "").split(":").filter(u => u)
    property int pick: 0
    property string secret: ""
    property string note: ""
    property bool refused: false
    Facts { id: facts }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) { Greetd.respond(root.secret); root.secret = "" }
            else { if (error) root.note = message; Greetd.respond("") }
        }
        function onAuthFailure(message) { root.refused = true; trial.answer(false) }
        function onReadyToLaunch() { trial.answer(true) }
        // After a refusal, greetd also reports that the old try is gone. That is normal, so it is not shown.
        function onError(error) { if (root.refused) return; root.note = error; trial.answer(false) }
    }
    Trial {
        id: trial
        onRefused: page.text = ""
        onOpened: Greetd.launch(["nerv-session"])
        onModeChanged: if (mode === "rest") root.note = ""
    }

    FloatingWindow {
        color: Look.bg
        Auth {
            id: page
            anchors.fill: parent
            login: true
            who: root.users[root.pick] || ""
            mode: trial.mode; note: root.note; tries: trial.tries; past: trial.past; took: trial.took; reel: trial.reel; scene: trial.scene; need: trial.need; verdict: trial.verdict; whole: trial.whole; pace: trial.pace
            onTextChanged: if (text.length === 1) facts.ask()
            hints: (root.users.length > 1 ? ["TAB   next person"] : []).concat(["F3    text login", "F10   restart", "F12   power off"])
            onRetype: trial.retype()
            onSubmit: s => {
                if (trial.mode !== "rest" && trial.mode !== "no") return;
                root.refused = false; root.note = ""; root.secret = s;
                trial.ask({ rules: "GREETD", user: who, layout: layout, caps: caps, screens: Quickshell.screens.length, before: facts.before, now: facts.now }, 7500);
                Greetd.createSession(root.users[root.pick]);
            }
            onKey: code => {
                if (trial.mode === "think" || trial.mode === "yes") return;
                if (code === Qt.Key_Tab && root.users.length) { root.pick = (root.pick + 1) % root.users.length; page.text = "" }      // the wrong tries still count: one number for the whole screen
                if (code === Qt.Key_F3) Qt.exit(3);
                if (code === Qt.Key_F10) Quickshell.execDetached(["systemctl", "reboot"]);
                if (code === Qt.Key_F12) Quickshell.execDetached(["systemctl", "poweroff"]);
            }
        }
    }
}
