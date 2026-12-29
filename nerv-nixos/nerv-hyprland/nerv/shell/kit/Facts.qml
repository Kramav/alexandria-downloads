import QtQuick
import Quickshell
import Quickshell.Io
// Facts for the debate: once when the screen comes, and again at the first letter, so that they are fresh at Enter.
Scope {
    id: f
    property var before: null
    property var now: null
    function ask() { if (!p.running) p.running = true }
    Component.onCompleted: ask()
    Process {
        id: p
        command: ["nerv-facts"]
        stdout: StdioCollector { onStreamFinished: { try { const d = JSON.parse(text); if (!f.before) f.before = d; f.now = d } catch (e) {} } }
    }
}
