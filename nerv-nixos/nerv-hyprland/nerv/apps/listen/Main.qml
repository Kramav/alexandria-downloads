import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
// What Listen knows. The helper nerv-listen runs only while the window is open or listens; it does not listen before you say so.
Scope {
    id: root
    property var trail: ["ask"]                 // the pages up to here: ask, who, list, text, find, build, learn
    readonly property string page: trail[trail.length - 1]
    function go(p) { trail = trail.indexOf(p) >= 0 ? trail.slice(0, trail.indexOf(p) + 1) : trail.concat([p]) }
    function back() { if (trail.length > 1) { trail = trail.slice(0, -1); return true } return false }

    property var places: []
    property string place: ""
    property bool ready: false
    property bool tools: true
    property bool live: false
    property string source: ""                  // where the record comes from
    property string note: ""
    property bool bad: false
    property string command: ""
    property var sum: ({ rows: [], packets: 0, size: 0, locked: 0, secs: 0, missed: 0, count: 0 })
    property string who: ""                     // the chosen partner
    readonly property var partner: sum.rows.find(r => r.ip === who) || null
    property var list: ({ rows: [], total: 0, bad: "", filter: "", file: "", names: {} })
    property string listTitle: ""
    property bool loads: false
    property int at: 0
    readonly property var row: list.rows[at] || null
    property var talks: []
    property int talk: 0
    property var layers: []
    property var text: ({ lines: [], locked: false })
    property var counts: ({})
    property var values: ({ partner: [], tcp: [], udp: [], site: [] })
    property var commands: []
    property var lessons: []
    property int lesson: 0
    property var learned: []                    // numbers of the finished lessons
    property var answer: null
    property var tried: ({ rows: [], total: 0, bad: "" })      // what the filter of a lesson shows
    property int turn: 0
    property var blocks: [{ join: "and", what: 0, is: 0, value: "" }]

    FileView { path: Look.etc + "/shell/parts/listen/commands.json"; blockLoading: true; onLoaded: root.commands = Look.table(text()) }
    FileView { path: Look.etc + "/shell/parts/listen/lessons.json"; blockLoading: true; onLoaded: root.lessons = Look.table(text()) }
    FileView {
        id: progress
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/nerv/lessons.json"
        blockLoading: true; printErrors: false
        onLoaded: { const d = Look.table(text()); if (Array.isArray(d.done)) root.learned = d.done.filter(n => Number.isInteger(n)); root.lesson = Math.max(0, root.lessons.findIndex((l, i) => root.learned.indexOf(i) < 0)) }
    }
    function finish(n) { if (learned.indexOf(n) < 0) { learned = learned.concat([n]); progress.setText(JSON.stringify({ done: learned }) + "\n") } }

    property var waits: []                      // orders from before the helper was ready
    function send(o) { if (!helper.running) helper.running = true; if (ready) helper.write(JSON.stringify(o) + "\n"); else waits = waits.concat([o]) }
    function say(text, wrong) { note = text; bad = wrong === true; quiet.restart() }
    Timer { id: quiet; interval: 9000; onTriggered: { root.note = ""; root.bad = false } }

    function listen() { if (!place) { say("There is no network to listen to.", true); return } note = ""; source = place; who = ""; send({ do: "listen", on: place }); live = true }
    function stop() { send({ do: "stop" }) }
    function practice() { source = "practice"; who = ""; send({ do: "practice" }) }
    function openFile(path) { source = path; who = ""; send({ do: "open", file: path }) }
    function forget() { source = ""; who = ""; list = { rows: [], total: 0, bad: "", filter: "", file: "", names: {} }; send({ do: "forget" }) }
    function show(filter, title, fold) { turn++; loads = true; at = 0; layers = []; listTitle = title; send({ do: "packets", filter: filter, fold: fold === true, id: turn }); go("list") }
    function hear(ip) { who = ip; talk = 0; talks = []; send({ do: "talks", ip: ip }) }
    function hearTalk(n) { if (!talks.length) return; talk = (n + talks.length) % talks.length; const t = talks[talk]; show(t.filter, (partner && partner.program ? partner.program + " and " : "") + title(who), true) }
    function title(ip) { const r = sum.rows.find(r => r.ip === ip); return r && r.name || (list.names || {})[ip] || ip }
    function choose(n) { if (!list.rows.length) return; at = Math.max(0, Math.min(list.rows.length - 1, n)); detail.restart() }
    Timer { id: detail; interval: 120; onTriggered: if (root.row && root.list.file) root.send({ do: "packet", file: root.list.file, n: root.row.n }) }
    function follow() { if (row && row.way) { text = { lines: [], locked: false }; send({ do: "follow", file: list.file, row: { from: row.from, to: row.to, p1: row.p1, p2: row.p2, way: row.way } }); go("text") } }
    function find() { counts = ({}); send({ do: "counts", filters: commands.map(c => c.filter) }); go("find") }
    function build() { send({ do: "values" }); go("build") }
    function shark(filter) { send({ do: "wireshark", filter: filter || "" }) }
    function copy(text) { Quickshell.execDetached(["wl-copy", "--", text]); say("Copied: " + text) }
    function learn(n) { if (n !== undefined) lesson = Math.max(0, Math.min(lessons.length - 1, n)); answer = null; tried = { rows: [], total: 0, bad: "" }; go("learn"); if (source !== "practice" && !live && !sum.packets) practice() }
    function check(text) { send({ do: "answer", n: lesson, text: text }) }
    function attempt(text) { trying.filter = text; trying.restart() }
    Timer { id: trying; interval: 250; property string filter: ""; onTriggered: root.send({ do: "packets", filter: filter, id: -1, file: Look.etc + "/shell/parts/listen/practice.pcap" }) }

    Process {
        id: helper
        command: ["nerv-listen", "serve"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: t => {
                let d = {}; try { d = JSON.parse(t) } catch (e) { return }
                if (d.e === "ready") { root.ready = true; root.tools = d.tools; root.places = d.places; if (!root.place || !d.places.some(p => p.id === root.place)) root.place = (d.places.find(p => p.up) || { id: "" }).id; const w = root.waits; root.waits = []; w.forEach(root.send) }
                else if (d.e === "places") root.places = d.places;
                else if (d.e === "live") root.command = d.command;
                else if (d.e === "partners") { root.sum = d; root.live = d.live; if (!root.who && d.rows.length) root.who = d.rows[0].ip }
                else if (d.e === "talks") { root.talks = d.rows; root.hearTalk(0) }
                else if (d.e === "packets") { if (d.id === -1) root.tried = d; else if (d.id === root.turn) { root.list = d; root.loads = false; root.choose(0) } }
                else if (d.e === "packet") { if (root.row && d.n === root.row.n) root.layers = d.layers }
                else if (d.e === "follow") root.text = d;
                else if (d.e === "counts") root.counts = d.counts;
                else if (d.e === "values") root.values = d;
                else if (d.e === "answer") { root.answer = d; if (d.good) root.finish(d.n) }
                else if (d.e === "note") root.say(d.text);
                else if (d.e === "fail") { root.live = root.live && !!root.sum.packets; root.loads = false; root.say(d.text, true) }
            }
        }
        onExited: { root.ready = false; root.live = false; root.waits = [] }
    }

    App {
        id: frame
        title: "Listen"; w: 1500; h: 900
        // Closed means closed: the listening ends and the record is gone.
        onOpenChanged: if (open) { helper.running = true; if (root.ready) root.send({ do: "places" }) } else { helper.running = false; root.trail = ["ask"]; root.source = ""; root.who = ""; root.note = ""; root.sum = { rows: [], packets: 0, size: 0, locked: 0, secs: 0, missed: 0, count: 0 }; root.list = { rows: [], total: 0, bad: "", filter: "", file: "", names: {} } }
        view: Component { Pages { ear: root; app: frame } }
    }
    IpcHandler {
        target: "wire"                          // "listen" is a word of the quickshell command itself
        function toggle(): void { frame.toggle() }
        function open(): void { frame.show() }
        function close(): void { frame.open = false }
        function practice(): void { root.practice(); root.go("who") }
        function show(filter: string): void { root.show(filter, "Filter") }
        function learn(n: int): void { root.learn(n - 1) }
        function state(): string { return JSON.stringify({ open: frame.open, page: root.page, live: root.live, ready: root.ready, places: root.places, place: root.place, note: root.note, packets: root.sum.packets, partners: root.sum.rows, total: root.list.total, bad: root.list.bad, filter: root.list.filter, at: root.at, layers: root.layers.length, text: root.text.lines.length, counts: root.counts, lesson: root.lesson, learned: root.learned, answer: root.answer, view: frame.window ? frame.window.seen() : null }) }
    }
}
