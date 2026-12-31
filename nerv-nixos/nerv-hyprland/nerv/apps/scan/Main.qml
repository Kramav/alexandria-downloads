import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
// What Scan knows: your network, the scan that runs now, and what it found. The helper nerv-scan starts nmap; nothing runs before you press Enter.
Scope {
    id: root
    property var home: ({ net: "", mine: [], router: "", name: "", before: [], ready: true })
    property bool known: false
    property string page: "aim"                 // aim, map or door
    property string target: ""
    readonly property var depths: ["who", "quick", "programs", "all", "own"]
    property int depth: 1
    property var plan: ({ commands: [], root: false, addresses: null, bad: "" })
    // The scan
    property bool works: false
    property string state: "idle"               // idle, works, done, no
    property string note: ""
    property string task: ""
    property real part: 0
    property int left: -1
    property int step: 1
    property int steps: 1
    property int took: 0
    property var commands: []
    property int before: 0
    property var lost: []
    property var hosts: []
    property string at: ""                      // the chosen device
    readonly property var host: hosts.find(h => h.ip === at) || null
    readonly property int doors: hosts.reduce((n, h) => n + h.ports.length, 0)
    readonly property int fresh: hosts.reduce((n, h) => n + (h.new ? 1 : 0) + h.ports.filter(p => p.new).length, 0)

    function clear() { hosts = []; lost = []; at = ""; note = ""; task = ""; part = 0; left = -1; step = 1; steps = 1; took = 0; commands = [] }
    function start() {
        if (works || !target.trim() || plan.bad) return "not possible";
        clear(); state = "works"; works = true; page = "map";
        run.command = ["nerv-scan", "run", depths[depth], target.trim()]; run.running = true;
        return "done";
    }
    function stop() { if (works) { run.signal(15); state = "no"; note = "You stopped the scan. The devices below were found before that." } }
    function open(time) { if (!works) { old.command = ["nerv-scan", "show", String(time)]; old.running = true } }
    function choose(ip) { at = ip }
    function next(n) { if (hosts.length) { const i = hosts.findIndex(h => h.ip === at); at = hosts[(i + n + hosts.length) % hosts.length].ip } }
    function copy(text) { Quickshell.execDetached(["wl-copy", "--", text]) }
    function name(h) { return h.me ? (home.name || "this computer") : h.name ? h.name.replace(/\.(local|lan|home|fritz\.box)$/, "") : h.router ? "router" : h.maker ? h.maker.split(/[ ,]/)[0] : "no name" }
    function number(ip) { return ip.indexOf(":") >= 0 ? 0 : ip.split(".").reduce((n, p) => n * 256 + Number(p), 0) }
    function take(h) { hosts = hosts.filter(o => o.ip !== h.ip).concat([h]).sort((a, b) => number(a.ip) - number(b.ip) || (a.ip < b.ip ? -1 : 1)); if (!at && !h.me) at = h.ip }

    onTargetChanged: think.restart()
    onDepthChanged: think.restart()
    Timer { id: think; interval: 150; onTriggered: if (root.target.trim()) { ask.running = false; ask.command = ["nerv-scan", "plan", root.depths[root.depth], root.target.trim()]; ask.running = true } else root.plan = { commands: [], root: false, addresses: null, bad: "" } }
    Process { id: ask; stdout: SplitParser { onRead: t => { const d = root.read(t); if (d.e) root.plan = { commands: d.commands || [], root: d.root === true, addresses: d.addresses, bad: d.e === "fail" ? d.text : "" } } } }
    function read(line) { try { return JSON.parse(line) } catch (e) { return ({}) } }
    Process {
        id: look
        command: ["nerv-scan", "home"]
        stdout: SplitParser { onRead: t => { const d = root.read(t); if (d.e !== "home") return; root.home = d; root.known = true; if (!root.target) root.target = d.net } }
    }
    Process {
        id: old
        stdout: SplitParser {
            onRead: t => {
                const d = root.read(t); if (d.e !== "kept") return;
                root.clear(); const s = d.scan; root.target = s.target; root.depth = Math.max(0, root.depths.indexOf(s.depth));
                root.commands = s.commands; root.took = s.took; s.hosts.forEach(root.take); if (!root.at && root.hosts.length) root.at = root.hosts[0].ip; root.state = "done"; root.note = "A kept result, " + Qt.formatDateTime(new Date(s.time * 1000), "d MMM, hh:mm") + "."; root.page = "map";
            }
        }
    }
    Process {
        id: run
        stdout: SplitParser {
            onRead: t => {
                const d = root.read(t);
                if (d.e === "start") { root.commands = d.commands; root.before = d.before; root.steps = d.commands.length }
                else if (d.e === "task") root.task = d.text;
                else if (d.e === "part") { root.part = d.part; root.left = d.left; root.step = d.step; root.steps = d.of }
                else if (d.e === "host") root.take(d.host);
                else if (d.e === "done") { root.state = "done"; root.took = d.took; root.lost = d.lost; root.part = 1; root.hosts = root.hosts.map(h => Object.assign({}, h, { done: true })); if (!root.at && root.hosts.length) root.at = root.hosts[0].ip }
                else if (d.e === "fail") { root.state = "no"; root.note = d.text }
            }
        }
        onExited: { root.works = false; if (root.state === "works") { root.state = "no"; root.note = "The scan stopped before its end." } look.running = true }
    }

    App {
        id: frame
        title: "Scan"; w: 1500; h: 900
        onOpenChanged: if (open) { look.running = true; if (!root.works) root.page = root.hosts.length && root.page !== "aim" ? root.page : "aim" }
        view: Component { Pages { scan: root; app: frame } }
    }
    IpcHandler {
        target: "scan"
        function toggle(): void { frame.toggle() }
        function open(): void { frame.show() }
        function close(): void { frame.open = false }
        function aim(target: string, depth: string): void { root.target = target; root.depth = Math.max(0, root.depths.indexOf(depth)); root.page = "aim" }
        function start(): string { return root.start() }
        function state(): string { return JSON.stringify({ open: frame.open, page: root.page, target: root.target, plan: root.plan, state: root.state, note: root.note, part: root.part, at: root.at, hosts: root.hosts, lost: root.lost, fresh: root.fresh }) }
    }
}
