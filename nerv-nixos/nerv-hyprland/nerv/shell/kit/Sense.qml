pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The readings of this computer, from the nerv-sense program.
Singleton {
    id: root
    property var s: ({ host: "", threads: [], magi: ["low", "low", "low"], faults: [null, null, null], gpuKind: "graphics", sync: null, net: 0, disks: [], heat: null, fan: null, keys: false, services: [], shield: [], battery: null, alarms: [], warnings: [], tags: ({}), limits: [[75, 90], [75, 90], [75, 90]], failed: [] })
    property var task: null
    property var net: new Array(14).fill(0)
    property var heat: new Array(31).fill(null)
    property var fan: new Array(31).fill(null)
    // The last 60 seconds, five points a second. On battery there is one reading a second, and the points between are drawn straight.
    property var pilot: new Array(301).fill(0)
    property var unit: new Array(301).fill(0)
    property int tick: 0
    readonly property bool onBattery: s.battery !== null && s.battery !== undefined && s.battery.draining
    function push(list, value, points) {
        const last = list[list.length - 1], add = [];
        for (let i = 1; i <= points; i++) add.push(last + (value - last) * i / points);
        return list.slice(points).concat(add);
    }
    Process {
        id: p
        command: ["nerv-sense"]; running: true
        stdout: SplitParser {
            onRead: line => {
                let d; try { d = JSON.parse(line) } catch (e) { return }
                if (d.curve) {
                    const n = Math.max(1, Math.round(d.step * 5));
                    root.pilot = root.push(root.pilot, d.curve[0] / 10, n);
                    root.unit = root.push(root.unit, d.curve[1], n);
                    root.tick++;
                } else if (d.task !== undefined) root.task = d.task;
                else {
                    root.heat = root.heat.slice(1).concat([d.heat === null ? null : d.heat / 100]);
                    root.fan = root.fan.slice(1).concat([d.fan]);
                    root.net = root.net.slice(1).concat([d.net]);
                    root.s = d;
                }
            }
        }
        onExited: again.start()
    }
    Timer { id: again; interval: 3000; onTriggered: p.running = true }
}
