import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
// The ways out of one alarm. What each one gives is measured now. Nothing runs without Enter.
Panel {
    id: s
    property var a: null                  // the alarm, live
    property var ways: []                 // from nerv-solve: {name, gain, cmd, run}
    property bool looked: false
    readonly property var way: ways[pick] || null
    signal ran()
    kanji: Look.tr(a && !a.red ? "注意" : "警報"); title: a ? a.title : ""; tint: a && !a.red ? Look.warn : Look.alert
    under: a ? [a.value, a.more || ""].filter(t => t).join(" ") : "IT IS OVER"
    rows: ways.map(w => [w.name, w.gain])
    keys: [["↑ ↓", "choose"], ["ENTER", "run it"], ["ESC", "back"]]
    onChosen: if (way && way.run && way.run.length) { Quickshell.execDetached(way.run); ran() }
    Mono { visible: !s.ways.length; x: 300; base: s.page.field + 53; text: s.looked ? "NO WAY IS KNOWN" : "LOOKING" }
    Mono { x: 20; base: s.below + 46; text: "RUNS"; opacity: 0.85; visible: !!s.way }
    Mono { x: 300; y: s.below + 26; width: 480; wrapMode: Text.WrapAnywhere; maximumLineCount: 3; elide: Text.ElideRight; text: s.way ? s.way.cmd || "NOTHING: YOU DO THIS YOURSELF" : ""; color: s.way && s.way.cmd ? Look.ok : Look.ink }
    Mono { x: 20; y: s.below + 130; width: 770; wrapMode: Text.WordWrap; text: s.a ? s.a.line || "" : ""; color: Look.num }
    Process {
        command: ["nerv-solve"].concat(s.a && s.a.act ? s.a.act.slice(1) : []); running: true
        // First the names, then one line for each measured gain.
        stdout: SplitParser { onRead: line => { try { const d = JSON.parse(line); if (d.ways) s.ways = d.ways; else s.ways = s.ways.map((w, i) => i === d.at ? Object.assign({}, w, { gain: d.gain }) : w) } catch (e) {} } }
        onExited: s.looked = true
    }
}
