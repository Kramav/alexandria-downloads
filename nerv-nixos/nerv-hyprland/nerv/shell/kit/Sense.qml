pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The readings of this computer, from the nerv-sense program.
Singleton {
    id: root
    property var s: ({ cpu: 0, threads: [], mem: 0, gpu: 0, gpuLabel: "GRAPHICS", net: 0, disks: [], heat: null, load: 0, services: [], shield: [], battery: null, alarms: [], failed: [] })
    property var net: new Array(14).fill(0)
    readonly property bool onBattery: s.battery !== null && s.battery !== undefined && s.battery.draining
    Process {
        id: p
        command: ["nerv-sense"]; running: true
        stdout: SplitParser {
            onRead: line => {
                try { root.s = JSON.parse(line) } catch (e) { return }
                // This change also tells the wall that a new reading is complete.
                root.net = root.net.slice(1).concat([root.s.net]);
            }
        }
        onExited: again.start()
    }
    Timer { id: again; interval: 3000; onTriggered: p.running = true }
}
