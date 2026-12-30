import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.kit
// Which player the deck shows, and what the keys do to it. Everything comes from the players themselves over MPRIS,
// the common music interface of Linux. Tape stores nothing and loads nothing: a cover picture could be an address in the internet.
Scope {
    id: root
    property Component piece: Component { Small { deck: root } }       // the small one on the wall
    property bool open: false
    property string want: ""            // the player that you chose
    property string last: ""            // the player that started last
    readonly property var players: Mpris.players.values.filter(p => p.dbusName.indexOf("playerctld") < 0)
    readonly property string running: players.filter(p => p.isPlaying).map(p => p.dbusName).join("\n")
    readonly property var player: byName(want) || byName(last) || players[0] || null
    readonly property bool plays: player !== null && player.isPlaying
    function byName(n) { return n && players.find(p => p.dbusName === n) || null }
    // A player that starts comes to the deck, unless the one that you chose still plays.
    property var before: []
    onRunningChanged: {
        const now = running ? running.split("\n") : [], fresh = now.filter(n => before.indexOf(n) < 0);
        before = now;
        if (want && fresh.indexOf(want) < 0 && fresh.length && now.indexOf(want) < 0) want = "";
        if (fresh.length && (!last || now.indexOf(last) < 0 || fresh.indexOf(last) >= 0)) last = fresh[fresh.length - 1];
        else if (now.length && now.indexOf(last) < 0) last = now[0];
    }

    readonly property string song: !player ? "" : player.trackTitle || "NO TITLE"
    readonly property string artist: !player ? "" : player.trackArtist || ""
    readonly property real length: player && player.lengthSupported && player.length > 0 ? player.length : 0      // seconds. 0: not known, as with radio
    property real at: -1                // seconds. -1: not known
    readonly property real part: length && at >= 0 ? Math.max(0, Math.min(1, at / length)) : 0
    function look() { at = player && player.positionSupported ? Math.max(0, player.position) : -1 }
    onPlayerChanged: look()
    onSongChanged: look()
    onPlaysChanged: look()
    // A jump inside a song is seen at once. The rest needs one look in each second.
    Connections { target: root.player; function onPositionChanged() { root.look() } }
    Timer { interval: 500; repeat: true; running: root.plays; onTriggered: root.look() }
    function time(s) {
        if (s < 0) return "--:--";
        const n = Math.floor(s), h = Math.floor(n / 3600), m = Math.floor(n / 60) % 60, two = x => String(x).padStart(2, "0");
        return h ? h + ":" + two(m) + ":" + two(n % 60) : m + ":" + two(n % 60);
    }

    readonly property bool canPlay: player !== null && (player.canTogglePlaying || (plays ? player.canPause || player.canControl : player.canPlay))
    readonly property bool canNext: player !== null && player.canGoNext
    readonly property bool canBack: player !== null && player.canGoPrevious
    function press(what) {
        if (!player) return "no player";
        if (what === "play" && canPlay) { if (player.canTogglePlaying) player.togglePlaying(); else if (plays) player.stop(); else player.play() }
        else if (what === "next" && canNext) player.next();
        else if (what === "previous" && canBack) player.previous();
        else return "not possible";
        return "done";
    }
    function choose(step) {
        if (players.length < 2) return;
        want = players[(players.indexOf(player) + step + players.length) % players.length].dbusName;
    }

    // Is the window on a workspace that you see now?
    readonly property var top: open ? Hyprland.toplevels.values.find(t => t.title === "Tape") || null : null
    readonly property bool seen: open && (!top || !top.workspace || top.workspace.active)
    function toggle() { if (!open) open = true; else if (seen) open = false; else { open = false; Qt.callLater(() => root.open = true) } }

    IpcHandler {
        target: "tape"
        function toggle(): void { root.toggle() }
        function open(): void { if (!root.open || !root.seen) root.toggle() }
        function close(): void { root.open = false }
        function play(): string { return root.press("play") }
        function next(): string { return root.press("next") }
        function previous(): string { return root.press("previous") }
        function choose(name: string): string { const p = root.players.find(p => p.identity.toLowerCase() === name.toLowerCase()); if (p) root.want = p.dbusName; return p ? "done" : "no player" }
        function state(): string {
            const d = root.window;
            return JSON.stringify({ open: root.open, seen: root.seen, players: root.players.map(p => [p.identity, p.isPlaying]), player: root.player ? root.player.identity : "", plays: root.plays, song: root.song, artist: root.artist,
                at: root.at, length: root.length, part: root.part, wall: Look.option("tape.wall"), deck: d ? d.state() : null });
        }
    }
    property var window: null
    LazyLoader {
        active: root.open
        FloatingWindow {
            id: win
            title: "Tape"
            implicitWidth: 1240; implicitHeight: 860; minimumSize: Qt.size(320, 220)
            color: Look.bg
            onClosed: root.open = false
            Deck {
                anchors.fill: parent; music: root
                limit: Math.max(0.6, Math.min(win.screen.width / 1920, win.screen.height / 1000))
                Component.onCompleted: root.window = this
                Component.onDestruction: root.window = null
            }
        }
    }
}
