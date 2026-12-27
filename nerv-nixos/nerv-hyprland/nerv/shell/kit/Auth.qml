import QtQuick
import qs.kit
import "Geo.js" as Geo
// The password screen, used by both the login and the lock.
// It only draws. The real check is done by PAM in lock.qml and by greetd in greeter.qml.
FocusScope {
    id: a
    property string title: "LOCKED"
    property string file: "LOCK_SYS"
    property string who: ""
    property string hint: ""
    property string note: ""              // a message from the password check
    property string mode: "rest"          // rest, think, yes, no
    property int tries: 0                 // wrong passwords so far
    property alias text: input.text
    signal submit(string secret)
    signal retype()                       // typing again after a refusal; the owner of "mode" goes back to rest
    signal key(int code)
    readonly property color tint: mode === "yes" ? Look.ok : mode === "no" ? Look.bad : mode === "think" ? Look.num : Look.line
    readonly property color block: mode === "yes" ? Look.area : Look.alert
    readonly property bool tall: height > width
    // After the right password, the MAGI glide to their place on the wall while the rest fades.
    property real glide: 0
    function leave() { if (Look.motion) gliding.start(); else glide = 1 }
    NumberAnimation { id: gliding; target: a; property: "glide"; from: 0; to: 1; duration: 700; easing.type: Easing.InOutCubic }
    // The known numbers of the web: 423 Locked, 401 Unauthorized, 200 OK. While checking there is no number yet.
    readonly property var codes: ({ rest: ["423", "LOCKED", "6"], think: ["", "CHECKING", "6"], no: ["401", "UNAUTHORIZED", "4"], yes: ["200", "OK", "6"] })
    property int beat: 0
    Timer { interval: 130; repeat: true; running: a.mode === "think" && Look.motion; onTriggered: a.beat++ }
    focus: true

    Backdrop { anchors.fill: parent }
    Stripes { opacity: 1 - a.glide; width: parent.width; height: 26 * page.scale; color: a.tint }
    Stripes { opacity: 1 - a.glide; width: parent.width; height: 26 * page.scale; anchors.bottom: parent.bottom; color: a.tint }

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
        Item {
            opacity: 1 - a.glide
            Title { x: 110; base: 130; size: 64; text: a.title; color: a.tint }
            Logo { x: 690; y: 76; width: 250; height: 250; color: a.tint }
            Clock { x: 110; y: 166; width: 560; height: 190; exact: true; color: a.mode === "no" ? Look.bad : Look.num }
            Code {
                x: 110; y: 392; tint: a.tint; type: false; number: a.codes[a.mode][0]
                rows: [["FILE", a.file], ["EXTENSION", a.tries + (a.tries === 1 ? " WRONG TRY" : " WRONG TRIES")], ["EX_MODE", a.codes[a.mode][1]], ["PRIORITY", a.codes[a.mode][2]]]
            }
            Poly { points: Geo.cut(110, 660, 690, 92, 14); stroke: a.tint; line: 3; fill: Qt.alpha(Look.bg, 0.6) }
            Repeater {
                model: Math.min(11, input.text.length)
                Cell { required property int index; r: 20; x: 143 + index * 58; y: 686; mode: a.mode === "no" ? "bad" : a.mode === "yes" ? "ok" : "busy" }
            }
            Word {
                x: 110; base: 796; width: 800; elide: Text.ElideRight; size: 32; color: a.tint; font.letterSpacing: 3
                text: a.note !== "" ? a.note.toUpperCase() : a.mode === "think" ? "ASKING THE SYSTEM" : a.mode === "yes" ? "WELCOME BACK" : a.mode === "no" ? "WRONG PASSWORD" : "PASSWORD OF " + a.who.toUpperCase()
            }
            Word { x: 110; base: a.tall ? 850 : 1036; size: 24; opacity: 0.7; text: a.hint }
        }
        Magi {
            readonly property real fromX: a.tall ? 540 : 1370
            readonly property real fromY: a.tall ? 1230 : 470
            scale: 0.95; transformOrigin: Item.TopLeft
            x: fromX + ((a.tall ? 540 : 960) - fromX) * a.glide - 435 * scale      // the end is the place in Wall.qml
            y: fromY + ((a.tall ? 790 : 455) - fromY) * a.glide - 332 * scale
            blocks: verdict(a.mode, a.beat)
            live: Look.motion && a.mode !== "think"      // while checking, the blocks switch at once
        }
    }
    Rectangle {
        visible: a.mode === "yes" || a.mode === "no"
        opacity: 1 - a.glide
        width: parent.width; height: 150 * page.scale; y: page.y + page.height / 2 + ((a.tall ? 1660 : 850) - page.height / 2) * page.scale; color: a.block
        Row {
            anchors.centerIn: parent; scale: page.scale * (a.tall ? 0.8 : 1); spacing: 70
            Title { size: 104; color: Look.bg; text: a.mode === "yes" ? "承認" : "否決"; anchors.verticalCenter: parent.verticalCenter }
            Word { size: 80; font.letterSpacing: 5; font.weight: Font.Bold; color: Look.bg; text: a.mode === "yes" ? "ACCESS GRANTED" : "ACCESS DENIED"; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Crt { anchors.fill: parent }
}
