import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
// What the AI window shows. The work itself is done by nerv-ai, a unit of its own: it goes on when this window closes or the wall restarts.
Scope {
    id: root
    property var partners: []
    property bool known: false
    property var talks: []                      // {id, title, state}: idle, works, asks
    property string talk: ""
    property string title: ""
    property string folder: ""
    property string partner: ""
    property string model: ""
    property var items: []                      // the rows of the talk. Their text changes in place, see changed().
    property var facts: ({})
    property real seconds: 0
    property real since: 0
    property var ask: null
    property string note: ""
    property var models: []                     // {partner, name, size}
    readonly property string state: { const t = talks.find(t => t.id === talk); return t ? t.state : "idle" }
    signal changed(int n)
    signal added(int n)
    signal another()

    function tell(d) { if (work.running) work.write(JSON.stringify(d) + "\n") }
    function say(text) { note = ""; tell({ do: "say", talk: talk, text: text }) }
    function answer(what, why) { if (ask) { tell({ do: "answer", talk: talk, say: what, why: why || "" }); ask = null } }
    function stop() { tell({ do: "stop", talk: talk }) }
    function setup() { Quickshell.execDetached(["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice", "kitty", "--class", "nerv-float", "-o", "background_opacity=0.95", "--hold", "nerv-ai", "add"]) }
    function other(n) { const t = talks.filter(t => t.id !== talk)[n]; if (t) tell({ do: "show", talk: t.id }) }

    Process {
        id: work
        command: ["nerv-ai", "link"]
        running: frame.open; stdinEnabled: true
        stdout: SplitParser { onRead: line => { let d = {}; try { d = JSON.parse(line) } catch (e) { return } root.hear(d) } }
        onRunningChanged: if (!running) { root.known = false; root.items = []; root.ask = null; if (frame.open) again.start() }
    }
    Timer { id: again; interval: 1500; onTriggered: if (frame.open && !work.running) work.running = true }
    readonly property bool seen: frame.seen
    onSeenChanged: tell({ do: "seen", on: seen })
    property var grown: ({})
    Timer { id: soon; interval: 50; onTriggered: { const g = root.grown; root.grown = ({}); for (const n in g) root.changed(Number(n)) } }
    function hear(d) {
        if (d.t === "hello") { partners = d.partners; known = true }
        else if (d.t === "talks") talks = d.rows;
        else if (d.t === "note") note = d.text;
        else if (d.t === "models") models = models.filter(m => m.partner !== d.partner).concat(d.rows.map(m => ({ partner: d.partner, name: m.name, size: m.size })));
        else if (d.t === "talk") { talk = d.talk; title = d.title; folder = d.folder; partner = d.partner; model = d.model; items = d.items; ask = d.ask; note = ""; another() }
        else if (d.talk !== talk) return;
        else if (d.t === "facts") { facts = d.facts; seconds = d.seconds; since = d.since }
        else if (d.t === "ask") ask = d.ask;
        else if (d.t === "grow") { if (items[d.n]) { items[d.n].text += d.text; grown[d.n] = 1; soon.start() } }
        else if (d.t === "item") {
            const n = d.item.n, fresh = n >= items.length;
            items[n] = d.item;
            if (d.item.kind === "user" && title === "") title = d.item.text.replace(/\s+/g, " ").slice(0, 60);
            if (fresh) added(n); else changed(n);
        }
    }

    App {
        id: frame
        title: "AI window"; w: 1880; h: 1000
        view: Component { Talk { ai: root; app: frame } }
    }
    IpcHandler {
        target: "ai"
        function toggle(): void { frame.toggle() }
        function open(): void { frame.show() }
        function close(): void { frame.open = false }
        function here(folder: string): void { frame.show(); later.folder = folder; later.start() }
        function state(): string {
            return JSON.stringify({ open: frame.open, known: root.known, partners: root.partners, talks: root.talks, talk: root.talk, state: root.state, title: root.title, folder: root.folder, partner: root.partner, model: root.model, items: root.items, facts: root.facts, ask: root.ask, note: root.note, models: root.models.length, view: frame.window ? frame.window.state() : null });
        }
    }
    Timer { id: later; property string folder: ""; interval: 100; repeat: true; onTriggered: if (root.known && root.talk) { stop(); root.tell({ do: "new", folder: folder }) } }
}
