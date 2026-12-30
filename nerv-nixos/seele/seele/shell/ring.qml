import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

// The band at the bottom: a call of SEELE, or an appointment. It takes no key and no click. Super+S answers.
ShellRoot {
    id: root
    readonly property var date: { try { return JSON.parse(Quickshell.env("SEELE_DATE") || "null") } catch (e) { return null } }
    readonly property var known: { try { return JSON.parse(Quickshell.env("SEELE_CALL") || "null") } catch (e) { return null } }
    // An appointment stays. A call of SEELE leaves 12 seconds after you can see it: a large alarm of NERV lies above it.
    property bool covered: false
    property real rest: 1               // the light at its upper edge gets shorter
    Timer { interval: 100; repeat: true; running: !root.date && !root.covered; onTriggered: { root.rest -= 1 / 120; if (root.rest <= 0) Qt.quit() } }
    Process {
        id: nerv; command: ["quickshell", "ipc", "-p", "/etc/nerv/shell/wall.qml", "call", "nerv", "state"]
        stdout: StdioCollector { onStreamFinished: { try { root.covered = !!JSON.parse(text).kind } catch (e) { root.covered = false } } }
    }
    Timer { interval: 1000; repeat: true; running: Look.nerv && !root.date; triggeredOnStart: true; onTriggered: if (!nerv.running) nerv.running = true }
    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Quickshell.env("SEELE_SCREEN")) || Quickshell.screens[0]
        readonly property bool upright: screen.height > screen.width
        readonly property real k: upright ? screen.width / 1080 : Math.min(screen.width / 1920, screen.height / 1000)
        anchors { bottom: true; left: true; right: true }
        implicitHeight: 160 * k
        exclusionMode: ExclusionMode.Ignore           // it lies on top and moves no window
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "seele-ring"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}
        onBackingWindowVisibleChanged: if (backingWindowVisible) console.log("SEELE ready")
        Item {
            id: band
            readonly property real wide: win.width / win.k
            width: wide; height: 160; scale: win.k; transformOrigin: Item.TopLeft
            transform: Translate { NumberAnimation on y { from: Look.motion ? 118 * win.k : 0; to: 0; duration: 300; easing.type: Easing.OutCubic } }
            Rectangle { y: 42; width: parent.width; height: 118; color: Look.black }
            Rectangle { y: 22; width: band.wide * root.rest; height: 20; opacity: 0.45; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Look.violet } } }
            Rectangle { y: 42; width: band.wide; height: 5; color: Look.violet; opacity: 0.35 }
            Rectangle { y: 42; width: band.wide * root.rest; height: 5; color: Look.lamp }
            Word { x: 20; base: 130; size: 80; font.family: Look.kanji; font.weight: Font.Black; text: Look.tr(root.date ? "定刻" : "着信") }
            Word { id: name; x: win.upright ? 220 : 300; base: 122; size: 54; font.letterSpacing: 1; text: root.date ? "SEELE 01" : "SEELE CALLS"; color: Look.ink }
            Mono {
                x: name.x + name.width + 40; base: 118; width: key.x - x - 30; elide: Text.ElideRight; color: Look.hot
                text: root.date ? root.date.time + "   " + root.date.text.toUpperCase() : root.known ? root.known.count + (root.known.count === 1 ? " FINDING" : " FINDINGS") + (root.known.since ? " SINCE " + root.known.since.toUpperCase() : "") : ""
            }
            Rectangle {
                id: key
                x: answer.x - width - 16; y: 90; width: keys.width + 24; height: 38; color: Look.line
                Mono { id: keys; x: 12; base: 26; size: 19; font.weight: Font.DemiBold; color: Look.ground; text: Look.set.key ? Look.set.key.replace(/ /g, "") : "seele call" }
            }
            Word { id: answer; x: band.wide - 24 - width; base: 117; size: 27; font.weight: Font.Medium; text: "Answer"; color: Look.ink }
        }
    }
}
