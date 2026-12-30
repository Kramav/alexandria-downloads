import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
// What Launch knows: the games on this computer, read from the files of Steam, and the start that runs now.
Scope {
    id: root
    property bool known: false                  // the list was read
    property string steam: ""                   // the folder of Steam
    property bool command: false
    property var games: []
    property int at: 0
    readonly property var game: games[at] || null
    // idle, start (Steam works), open (the window is there), no (it did not work)
    property string state: "idle"
    property string note: ""
    property string steamSays: ""
    property int waited: 0

    function look() { if (!list.running && state !== "start") list.running = true }
    Process {
        id: list
        command: ["nerv-launch", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d = {}; try { d = JSON.parse(text) } catch (e) {}
                const old = root.game ? root.game.id : "";
                root.steam = d.root || ""; root.command = d.command === true; root.games = d.games || []; root.known = true;
                root.at = Math.max(0, root.games.findIndex(g => g.id === old));
            }
        }
    }
    // Steam may finish a download while you look.
    Timer { interval: 5000; repeat: true; running: frame.seen; triggeredOnStart: true; onTriggered: root.look() }

    function choose(step) { if (state !== "start" && games.length) { state = "idle"; at = Math.max(0, Math.min(games.length - 1, at + step)) } }
    function launch() {
        if (!game || !game.ready || state === "start") return "not possible";
        note = ""; steamSays = ""; waited = 0; state = "start";
        run.command = ["nerv-launch", "run", game.id]; run.running = true;
        return "done";
    }
    function stop() { run.running = false; state = "idle" }
    function openSteam() { Quickshell.execDetached(["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice", "steam", "steam://open/games"]) }
    Process {
        id: run
        stdout: SplitParser {
            onRead: line => {
                let d = {}; try { d = JSON.parse(line) } catch (e) { return }
                if (d.step === "steam") root.steamSays = d.text;
                else if (d.step === "wait") root.waited = d.text;
                else if (d.step === "window") { root.note = d.text; root.state = "open"; leave.restart() }
                else if (d.step === "no") { root.note = d.text; root.state = "no" }
            }
        }
        onExited: code => { if (root.state === "start") { root.note = "THE START STOPPED"; root.state = "no" } }
    }
    // The game has the screen now.
    Timer { id: leave; interval: Look.motion ? 1100 : 100; onTriggered: { frame.open = false; root.state = "idle" } }

    App {
        id: frame      // not "app": the view has a property of that name
        title: "Launch"; w: 1700; h: 980
        onOpenChanged: if (!open && root.state !== "start") root.state = "idle"
        view: Component { Shafts { launch: root; app: frame } }
    }
    IpcHandler {
        target: "launch"
        function toggle(): void { frame.toggle() }
        function open(): void { frame.show() }
        function close(): void { frame.open = false }
        function start(): string { return root.launch() }
        function choose(step: int): void { root.choose(step) }
        function state(): string { return JSON.stringify({ open: frame.open, state: root.state, note: root.note, steam: root.steam, waited: root.waited, at: root.at, games: root.games, view: frame.window ? frame.window.state() : null }) }
    }
}
