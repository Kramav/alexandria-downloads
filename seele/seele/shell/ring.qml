import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

// The strip under the bar: a call of SEELE, or an appointment. It takes no key and no click. Super+S answers.
ShellRoot {
    id: root
    readonly property var date: { try { return JSON.parse(Quickshell.env("SEELE_DATE") || "null") } catch (e) { return null } }
    // An appointment stays. A call of SEELE leaves 12 seconds after you can see it: NERV's alerts lie above it.
    property bool covered: false
    Timer { interval: 12000; running: !root.date && !root.covered; onTriggered: Qt.quit() }
    Process {
        id: nerv; command: ["quickshell", "ipc", "-p", "/etc/nerv/shell/wall.qml", "call", "nerv", "state"]
        stdout: StdioCollector { onStreamFinished: { try { root.covered = !!JSON.parse(text).kind } catch (e) { root.covered = false } } }
    }
    Timer { interval: 1000; repeat: true; running: Look.nerv && !root.date; triggeredOnStart: true; onTriggered: if (!nerv.running) nerv.running = true }
    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Quickshell.env("SEELE_SCREEN")) || Quickshell.screens[0]
        readonly property real k: Math.min(screen.width / 1920, screen.height / 1080)
        anchors { top: true; left: true; right: true }
        implicitHeight: 58 * k
        exclusionMode: ExclusionMode.Normal; exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "seele-ring"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}
        onBackingWindowVisibleChanged: if (backingWindowVisible) console.log("SEELE ready")
        Item {
            width: win.width / win.k; height: 58; scale: win.k; transformOrigin: Item.TopLeft
            NumberAnimation on y { from: Look.motion ? -58 * win.k : 0; to: 0; duration: 240; easing.type: Easing.OutCubic }
            Rectangle { anchors.fill: parent; color: Look.ground; border { color: Look.line; width: 2 } }
            Row {
                id: words
                x: 34; spacing: 36; height: parent.height
                Word { text: root.date ? Look.tr("定刻") : Look.tr("着信"); size: 42; font.family: Look.kanji; font.weight: Font.Black; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: root.date ? ["SEELE 01", root.date.time, root.date.text.toUpperCase()] : ["INCOMING CALL", "SEELE"]
                    Word { required property string modelData; text: modelData; size: 36; font.weight: Font.Bold; font.letterSpacing: 2; width: Math.min(implicitWidth, 1000); elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            Hints { x: parent.width - 34 - width; y: 7; keys: [[Look.set.key ? Look.set.key.replace(/ /g, "") : "seele call", "Answer"]] }
        }
    }
}
