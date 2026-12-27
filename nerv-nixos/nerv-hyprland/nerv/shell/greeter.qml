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
    property string mode: "rest"
    property string note: ""
    property bool good: false
    property int tries: 0
    property bool refused: false

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) { Greetd.respond(root.secret); root.secret = "" }
            else { if (error) root.note = message; Greetd.respond("") }
        }
        function onAuthFailure(message) { root.refused = true; root.good = false; vote.restart() }
        function onReadyToLaunch() { root.good = true; vote.restart() }
        // After a refusal, greetd also reports that the old try is gone. That is normal, so it is not shown.
        function onError(error) { if (root.refused) return; root.note = error; root.good = false; vote.restart() }
    }
    Timer {
        id: vote; interval: Look.motion ? 700 : 1
        onTriggered: { root.mode = root.good ? "yes" : "no"; if (root.good) go.start(); else { root.tries++; page.text = ""; rest.restart() } }
    }
    Timer { id: rest; interval: 2500; onTriggered: if (root.mode === "no") { root.mode = "rest"; root.note = "" } }
    Timer { id: go; interval: Look.motion ? 700 : 1; onTriggered: { page.leave(); glide.start() } }
    Timer { id: glide; interval: Look.motion ? 720 : 1; onTriggered: Greetd.launch(["nerv-session"]) }

    FloatingWindow {
        color: Look.bg
        Auth {
            id: page
            anchors.fill: parent
            title: "NERV"; file: "LOGIN_SYS"
            who: root.users[root.pick] || ""
            mode: root.mode; note: root.note; tries: root.tries
            hint: (root.users.length > 1 ? "Tab: next person     " : "") + "F3: text login     F10: restart     F12: power off"
            onRetype: { rest.stop(); root.mode = "rest"; root.note = "" }
            onSubmit: s => { root.refused = false; root.note = ""; root.secret = s; root.mode = "think"; Greetd.createSession(root.users[root.pick]) }
            onKey: code => {
                if (root.mode === "think" || root.mode === "yes") return;
                if (code === Qt.Key_Tab && root.users.length) { root.pick = (root.pick + 1) % root.users.length; root.tries = 0; page.text = "" }
                if (code === Qt.Key_F3) Qt.exit(3);
                if (code === Qt.Key_F10) Quickshell.execDetached(["systemctl", "reboot"]);
                if (code === Qt.Key_F12) Quickshell.execDetached(["systemctl", "poweroff"]);
            }
        }
    }
}
