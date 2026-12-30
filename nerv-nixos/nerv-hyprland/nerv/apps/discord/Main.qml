import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
// What the Discord window knows. All of it comes from the Discord program on this computer, through nerv-discord.
Scope {
    id: root
    property string link: "start"               // start, number (no number yet), closed (Discord is not running), ask (Discord asks you), refused, ready
    property string note: ""
    property bool reads: false                  // Discord lets us see text
    property string me: ""
    property string part: "text"                // text or call
    property var servers: []
    property string server: ""
    property var channels: []
    property string channel: ""
    property string topic: ""
    property var messages: []
    property var fresh: ({})                    // new messages of the other channels, counted since this window opened
    property var people: []                     // in the call: {who, name, mute, deaf}
    property var speaks: ({})
    property var faces: ({})                    // pictures of people: files in memory
    property var shots: ({})
    property string call: ""                    // the name of the voice channel; "" = no call
    property real began: 0                      // when you joined, if this window saw it
    property bool mute: false
    property bool deaf: false
    property bool held: false                   // the mute came from here
    readonly property string speaker: { const p = people.find(p => speaks[p.who]); return !p ? "" : p.who === me ? "You are speaking" : p.name + " is speaking" }
    function nameOf(rows, id) { const r = rows.find(r => r.id === id); return r ? r.name : "" }
    function put(map, key, value) { const o = Object.assign({}, map); if (value === undefined) delete o[key]; else o[key] = value; return o }

    function tell(d) { if (work.running) work.write(JSON.stringify(d) + "\n") }
    function choose(step) {
        if (!channels.length) return;
        channel = channels[(channels.findIndex(c => c.id === channel) + step + channels.length) % channels.length].id;
        messages = []; fresh = put(fresh, channel); settle.restart();
    }
    Timer { id: settle; interval: 180; onTriggered: root.tell({ do: "channel", id: root.channel }) }     // hold the key: only the last one is loaded
    function chooseServer(step) { if (servers.length > 1) { messages = []; fresh = ({}); tell({ do: "server", id: servers[(servers.findIndex(c => c.id === server) + step + servers.length) % servers.length].id }) } }
    function answer() { if (link === "ready" && channel) tell({ do: "answer" }) }
    function press(what) { if (link === "ready") tell({ do: what, on: what === "mute" ? !mute : !deaf }) }
    function outside(cmd) { Quickshell.execDetached(["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice"].concat(cmd)) }
    function help() {
        if (link === "number") outside(["kitty", "--class", "nerv-float", "-o", "background_opacity=0.95", "--hold", "nerv-discord", "setup"]);
        else if (link === "closed") outside(["discord"]);
        else if (link === "refused") { link = "start"; tell({ do: "again" }) }
    }

    // It runs while the window is open. With a mute from here it stays, because Discord takes the mute back when the link ends.
    Process {
        id: work
        command: ["nerv-discord", "watch"]
        running: frame.open || root.held; stdinEnabled: true
        stdout: SplitParser { onRead: line => { let d = {}; try { d = JSON.parse(line) } catch (e) { return } root.hear(d) } }
        onRunningChanged: if (!running) { root.link = "start"; root.held = false; root.people = []; root.call = ""; root.speaks = ({}); root.messages = []; root.fresh = ({}) }
    }
    function hear(d) {
        if (d.t === "link") {
            link = d.state; note = d.note || "";
            if (d.state === "ready") { me = d.me; reads = d.reads; if (!d.reads) part = "call" }
            else { people = []; call = ""; speaks = ({}); held = false }
        } else if (d.t === "servers") servers = d.rows;
        else if (d.t === "channels") { server = d.server; channels = d.rows; channel = ""; messages = [] }
        else if (d.t === "messages") { channel = d.channel; topic = d.topic; messages = d.rows; fresh = put(fresh, channel) }
        else if (d.t === "message") { if (d.channel === channel) messages = messages.concat([d.message]).slice(-60); else fresh = put(fresh, d.channel, (fresh[d.channel] || 0) + 1) }
        else if (d.t === "face") faces = put(faces, d.who, "file://" + d.path);
        else if (d.t === "shot") shots = put(shots, d.id, "file://" + d.path);
        else if (d.t === "call") { call = d.name || (d.id ? "CALL" : ""); people = []; speaks = ({}); began = d.id && d.fresh ? Date.now() : 0 }
        else if (d.t === "person") { const i = people.findIndex(p => p.who === d.who); people = i < 0 ? people.concat([d]) : people.map(p => p.who === d.who ? d : p) }
        else if (d.t === "left") { people = people.filter(p => p.who !== d.who); speaks = put(speaks, d.who) }
        else if (d.t === "speaks") speaks = put(speaks, d.who, d.on || undefined);
        else if (d.t === "mine") { mute = d.mute; deaf = d.deaf; held = d.held }
        else if (d.t === "answer") frame.open = false;
        else if (d.t === "note") note = d.text;
    }

    App {
        id: frame
        title: "Discord window"; w: 980; h: 1000
        view: Component { Pane { talk: root; app: frame } }
    }
    IpcHandler {
        target: "discord"
        function toggle(): void { frame.toggle() }
        function open(): void { frame.show() }
        function close(): void { frame.open = false }
        function part(name: string): void { root.part = name === "call" ? "call" : "text" }
        function state(): string {
            return JSON.stringify({ open: frame.open, link: root.link, note: root.note, reads: root.reads, part: root.part, server: root.nameOf(root.servers, root.server), channel: root.nameOf(root.channels, root.channel), channels: root.channels.length, messages: root.messages, fresh: root.fresh,
                people: root.people, speaker: root.speaker, faces: Object.keys(root.faces).length, shots: Object.keys(root.shots).length, call: root.call, mute: root.mute, deaf: root.deaf, held: root.held, runs: work.running });
        }
    }
}
