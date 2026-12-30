pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The readings of this computer, from the nerv-sense program.
Singleton {
    id: root
    property var s: ({ host: "", threads: [], magi: ["low", "low", "low"], faults: [null, null, null], gpuKind: "graphics", net: 0, disks: [], heat: null, heatFor: null, fan: null, battery: null, alarms: [], warnings: [], signals: [], programs: [], failed: [], old: ({}), days: 0, restart: false })
    property var task: null
    property var net: new Array(18).fill(0)
    property string job: ""               // the program that the MAGI talk about
    property real age: 0                  // seconds since the last reading
    property double came: Date.now()
    property int said: -1
    readonly property bool onBattery: s.battery !== null && s.battery !== undefined && s.battery.draining
    signal typed()                        // a key was pressed. Which one, nobody knows.
    signal talk(var lines, string end)
    Process {
        id: p
        command: ["nerv-sense"]; running: true
        stdout: SplitParser {
            onRead: line => {
                let d; try { d = JSON.parse(line) } catch (e) { return }
                if (d.typed) root.typed();
                else if (d.task !== undefined) root.task = d.task;
                else {
                    root.came = Date.now(); root.age = 0;
                    root.net = root.net.slice(1).concat([d.net]);
                    root.s = d;
                    if (d.talk && d.talk.n !== root.said) { root.said = d.talk.n; root.job = d.talk.job || root.job; root.talk(d.talk.lines, d.talk.end || "") }
                }
            }
        }
        onExited: again.start()
    }
    Timer { id: again; interval: 3000; onTriggered: p.running = true }
    // A program that hangs is started again. Until the next reading comes, the wall says how old its numbers are.
    property double tried: 0
    Timer {
        interval: 1000; repeat: true; running: true
        onTriggered: {
            const a = (Date.now() - root.came) / 1000;
            root.age = a > 4 ? a : 0;
            if (a > 12 && Date.now() - root.tried > 20000) { root.tried = Date.now(); if (p.running) p.signal(9); else p.running = true }
        }
    }
}
