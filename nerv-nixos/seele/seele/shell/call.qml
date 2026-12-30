import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import "Geo.js" as Geo

// The call. A program of its own, started by "seele call". It draws what "seele --json" says and invents nothing.
ShellRoot {
    id: root
    readonly property var date: { try { return JSON.parse(Quickshell.env("SEELE_DATE") || "null") } catch (e) { return null } }
    property var rep: null
    readonly property var talk: rep ? rep.speech : null
    readonly property var stones: talk ? talk.stones : []
    readonly property int n: stones.length
    readonly property bool lone: n === 0
    readonly property var when: Geo.times(n, !!date)
    property bool ready: !!date || !!rep
    // open: the opening · read: until a key · last: Enter, the stones go out · box: the line is closed, one last word on the left
    property string mode: "open"
    property real t: 0
    property int sel: 0
    property bool near: false
    property real spoken: 0                 // seconds of this call
    property string ended: ""               // the line in the last box
    property string wrong: ""               // why saving failed
    property bool saved: false
    property bool band: false               // a large alarm of NERV lies over the call
    readonly property bool still: !Look.motion

    function go(m) { t = 0; mode = m }
    function toRead() { if (ready) { spoken = Math.max(spoken, 0); go("read") } }
    function hang(text) { ended = text; near = false; go("box") }
    function enter() {
        if (date) { write.command = ["seele", "answered"]; write.row = JSON.stringify(date.row); write.running = true }
        else { write.command = ["seele", "read"]; write.row = JSON.stringify(rep.baseline); write.running = true }
    }
    function press(e) {
        e.accepted = true;
        if ([Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_AltGr, Qt.Key_CapsLock].indexOf(e.key) >= 0 || e.modifiers & Qt.MetaModifier) return;
        const side = e.key === Qt.Key_Left ? -1 : e.key === Qt.Key_Right ? 1 : 0, esc = e.key === Qt.Key_Escape;
        if (e.isAutoRepeat && !(side && mode === "read")) return;
        if (mode === "box") { if (t > 0.3) Qt.quit(); return }
        if (mode === "last") { root.toBox(); return }
        if (esc && !(date && mode === "read")) { hang("NOTHING SAVED"); return }
        if (band || write.running) return;
        if (mode === "open") { toRead(); return }
        if (t < 0.4) return;                // the key that showed everything never saves
        if (date) enter();
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) enter();
        else if (lone) return;
        else if (side) sel = Geo.clamp(sel + side, 0, n - 1);
        else if (e.key === Qt.Key_Up || e.key === Qt.Key_Down) near = !near;
    }
    function toBox() { go("box") }
    Process {
        id: ask; command: ["seele", "--json"]; running: !root.date
        stdout: StdioCollector { onStreamFinished: { try { root.rep = JSON.parse(text) } catch (e) { console.error("SEELE: the report is not readable"); Qt.exit(3) } } }
    }
    Process {
        id: write
        property string row: ""
        stdinEnabled: true
        onStarted: write.write(row + "\n")
        stderr: StdioCollector { id: why }
        onExited: code => {
            root.saved = code === 0;
            root.wrong = code === 0 ? "" : (why.text.trim().split("\n").pop() || "NO ANSWER");
            const now = Qt.formatTime(new Date(), "HH:mm");
            root.ended = code !== 0 ? "NOT SAVED: " + root.wrong : root.date ? root.date.time + "  " + root.date.text : (root.n > 1 ? "ALL " : "") + "MARKED AS READ, " + now;
            root.near = false;
            root.go(root.date || code !== 0 || root.still ? "box" : "last");
        }
    }
    // NERV's alerts lie above the call. While the large one shows, the talk waits.
    Process {
        id: nerv; command: ["quickshell", "ipc", "-p", "/etc/nerv/shell/wall.qml", "call", "nerv", "state"]
        stdout: StdioCollector { onStreamFinished: { try { const k = JSON.parse(text); root.band = k.kind === "band" && k.z !== 0 } catch (e) { root.band = false } } }
    }
    Timer { interval: 700; repeat: true; running: Look.nerv && root.mode !== "box"; triggeredOnStart: true; onTriggered: if (!nerv.running) nerv.running = true }

    FrameAnimation {
        running: true
        onTriggered: {
            const d = Math.min(0.1, frameTime), m = root.mode;
            if (m !== "box") root.spoken += m === "open" && root.t < root.when.logo ? 0 : d;
            if (m === "open") {
                if (root.band) return;
                // The emblem waits until the report is there.
                if (!root.ready && root.t + d > (root.date ? 0.4 : 1.6)) return;
                root.t += d;
                if (root.still ? root.ready : root.t >= root.when.read) root.toRead();
            } else {
                root.t += d;
                if (m === "last" && root.t > page.out + 1.7) root.toBox();
                if (m === "box" && !root.wrong && root.t > page.boxEnd) Qt.quit();
            }
        }
    }
    IpcHandler {
        target: "seele"
        function state(): string { return JSON.stringify({ mode: root.mode, t: root.t, n: root.n, sel: root.sel, near: root.near, band: root.band, still: root.still, look: Look.look, ended: root.ended, sub: page.sub, status: page.status, ready: root.ready }) }
    }

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Quickshell.env("SEELE_SCREEN")) || Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal; exclusiveZone: 0          // the bar stays free
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "seele-call"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"
        onBackingWindowVisibleChanged: if (backingWindowVisible) console.log("SEELE ready")
        Item {
            id: page
            // The page of NERV: 1920 units wide, as high as the screen is. bar: the bar above this window.
            readonly property bool upright: win.screen.height > win.screen.width
            readonly property real k: upright ? win.screen.width / 1080 : Math.min(win.screen.width / 1920, win.screen.height / 1000)
            readonly property real wide: win.screen.width / k
            readonly property real high: win.screen.height / k
            readonly property real bar: (win.screen.height - win.height) / k
            readonly property real top0: Math.max(bar, 44)
            width: wide; height: high; y: -bar * k; scale: k; transformOrigin: Item.TopLeft
            focus: true
            Keys.onPressed: e => root.press(e)
            Component.onCompleted: forceActiveFocus()
            HoverHandler { cursorShape: Qt.BlankCursor }

            readonly property string m: root.mode
            readonly property real t: root.t
            readonly property var w: root.when
            readonly property bool quit: root.ended === "NOTHING SAVED"
            readonly property real out: root.lone ? 0.3 : 0.25 * root.n + 0.35
            readonly property real boxEnd: root.still ? 1.4 : quit ? 1.5 : 2.4
            // The desktop goes dark, and comes back at the end.
            readonly property real dark: m === "open" ? (root.still ? 1 : Geo.ease(Geo.ramp(t, 0, root.date ? 0.4 : 1.2))) : m === "box" && !root.wrong ? 1 - Geo.ease(Geo.ramp(t, boxEnd - (quit ? 0.6 : 1.6), boxEnd)) : 1
            readonly property real lit: m === "open" ? Geo.ease(Geo.ramp(t, 0, 0.2)) : m === "box" && !root.wrong ? 1 - Geo.ease(Geo.ramp(t, boxEnd - 0.5, boxEnd)) : 1
            readonly property bool one: root.lone && m !== "open" || m === "open" && (t < w.ring || root.lone) || m === "last" && t >= out
            readonly property real first: m === "read" ? (root.lone ? 1 : 0)
                : m === "last" ? (root.lone && t < 0.3 ? 1 - Geo.ramp(t, 0, 0.25) : Geo.ramp(t, out, out + 0.3) * (1 - Geo.ramp(t, out + 1.3, out + 1.6)))
                : m === "open" ? Geo.ramp(t, w.one, w.one + 0.4) * (root.lone ? 1 : 1 - Geo.ramp(t, w.ring - 0.3, w.ring)) : 0
            property real close: root.near ? 1 : 0
            Behavior on close { enabled: !root.still; NumberAnimation { duration: 1100; easing.type: Easing.InOutCubic } }
            property real turn: root.sel
            Behavior on turn { enabled: !root.still; NumberAnimation { duration: root.near ? 900 : 1; easing.type: Easing.InOutCubic } }
            readonly property var room: upright ? { cx: 540, half: 510, floor: high, tall: Math.min(1, (high - 1030) / 1000) } : { cx: 830 + (wide - 830) * 0.4826, half: 540 * (wide - 830) / 1090, floor: high, tall: (high - 114) / 1086 }
            readonly property var all: Geo.council(Math.max(1, root.n), room, close, turn)
            readonly property var alone: Geo.council(1, room, 0, 0)
            // What 01 or the chosen stone says.
            readonly property string sub: root.date ? (m === "box" || t < w.one && m === "open" ? "" : "The promised time has come. " + root.date.time + "." + (fits ? "" : " " + root.date.text.charAt(0).toUpperCase() + root.date.text.slice(1)))
                : !root.talk ? "" : m === "last" ? (t >= out ? "We will speak again." : "")
                : m === "box" ? "" : root.lone ? root.talk.opening
                : m === "read" ? root.stones[root.sel].say : t < w.ring ? root.talk.opening : ""
            readonly property bool fits: root.date ? root.date.text.length <= 22 && root.date.text.split(" ").every(x => x.length <= 12) : true
            readonly property var own: {
                if (!root.date) return m === "last" || !root.talk || !root.rep.clear ? ["SOUND", "ONLY"] : ["ALL CLEAR"];
                if (!fits) return ["APPOINTMENT", root.date.time];
                const x = root.date.text.toUpperCase().split(" "); let a = x.shift();
                while (x.length && (a + " " + x[0]).length <= Math.max(11, x.join(" ").length)) a += " " + x.shift();
                return x.length ? [a, x.join(" ")] : [a];
            }
            readonly property string status: (root.date ? "APPOINTMENT   " + root.date.time : root.talk ? "SINCE " + root.talk.since.toUpperCase() : "SINCE") + "   " + Geo.clock(root.spoken)
            readonly property var chosen: m === "read" && !root.lone ? root.stones[root.sel] : null

            Rectangle { y: page.bar; width: parent.width; height: parent.height; color: Look.black; opacity: page.dark }
            // The council, on the right side
            Item {
                id: scene
                x: page.upright ? 0 : 820; y: page.upright ? 980 : page.top0; width: page.wide - x; height: page.high - y; clip: true
                visible: page.m !== "box"
                Item {
                    x: -scene.x; y: -scene.y; width: page.wide; height: page.high
                    Repeater {
                        model: root.stones
                        Stone {
                            required property var modelData
                            required property int index
                            readonly property real go: page.m === "read" ? 1 : page.m === "last" ? 1 - Geo.ramp(page.t, 0.25 * index, 0.25 * index + 0.25) : page.m === "open" ? Geo.ramp(page.t, page.w.ring, page.w.ring + 0.5) : 0
                            readonly property real mine: page.w.talk + 0.9 * index
                            readonly property bool said: page.m !== "open" || page.t >= mine
                            readonly property bool now: page.m === "read" ? root.sel === index : page.m === "open" && page.t >= mine && page.t < mine + 0.9
                            view: Geo.view(page.all); high: page.all.high; drop: page.all.drop
                            place: Geo.place(index, root.n); number: "0" + (index + 2)
                            lines: said ? modelData.lines : ["SOUND", "ONLY"]
                            chosen: page.m === "read" && now; glow: now
                            solid: page.one ? 0 : go * (now ? 1 : 1 - 0.65 * page.close)
                            property real power: now ? 1 : 0.35
                            property real letter: !said ? 0.45 : modelData.dark ? (now ? 0.85 : 0.6) : now ? 1 : 0.88
                            Behavior on power { enabled: !root.still; NumberAnimation { duration: 250 } }
                            Behavior on letter { enabled: !root.still; NumberAnimation { duration: 250 } }
                            light: modelData.dark || page.one ? 0 : go * power * (now ? 1 : 1 - page.close)
                            words: solid * letter
                        }
                    }
                    Stone { view: Geo.view(page.alone); high: page.alone.high; drop: page.alone.drop; place: Geo.place(0, 1); number: "01"; lines: page.own; glow: true; solid: page.one ? page.first : 0; light: solid; words: solid }
                }
            }
            Item {          // the emblem, where the MAGI stand on the wall
                readonly property real u: (page.t - page.w.logo) / page.w.show
                width: page.upright ? 520 : 560; height: width
                x: (page.upright ? 540 : 830 + (page.wide - 830) * 0.468) - width / 2; y: (page.upright ? page.high * 0.72 : 44 + (page.high - 58) / 2 + 8) - height / 2
                opacity: page.m === "open" && !root.still && u > 0 && u < 1 && pic.status === Image.Ready ? (u < 0.3 ? u / 0.3 : u < 0.65 ? 1 : (1 - u) / 0.35) : 0
                visible: opacity > 0
                Image { id: pic; anchors.fill: parent; source: Look.logo; sourceSize: Qt.size(600, 600); mipmap: true; visible: !Look.tinted }
                MultiEffect { anchors.fill: parent; source: pic; blurEnabled: true; blur: 0.7; blurMax: 48; colorization: Look.tinted ? 1 : 0; colorizationColor: Look.red; opacity: 0.9 }
                MultiEffect { anchors.fill: parent; source: pic; visible: Look.tinted; colorization: 1; colorizationColor: Look.red }
            }
            Rectangle { y: page.top0; width: page.upright ? page.wide : 820; height: page.upright ? 936 : page.high; color: Look.black; opacity: page.lit }
            Record {
                id: note
                opacity: page.lit
                head: page.top0 + 48; low: page.upright ? 960 : page.high - 38
                readonly property bool said: page.m !== "open" || page.t >= page.w.one + 0.4
                readonly property bool counts: page.m === "read" || page.m === "last" && page.t < page.out || page.m === "open" && page.t >= page.w.talk
                kanji: Look.tr(page.m === "box" ? "終了" : root.date ? "定刻" : page.m === "open" && page.t < 1.2 ? "着信" : page.m === "open" && page.t < page.w.one ? "接続" : "通話中")
                title: page.m === "box" ? root.date && root.saved ? "CLOSED" : "CALL ENDED" : "SEELE"
                under: page.m === "box" ? root.ended.toUpperCase() : page.status
                rows: !counts ? [] : root.stones.map((d, i) => [d.lines[0], d.lines[1], d.dark, page.m === "read" || (page.m === "last" ? page.t < 0.25 * i + 0.2 : page.t >= page.w.talk + 0.9 * i + 0.1)])
                facts: page.m === "read" && root.lone && root.talk && root.rep.clear ? root.talk.checked : []
                pick: page.m === "read" && !root.lone ? root.sel : -1
                more: page.m === "read" && root.talk && root.talk.more ? "+" + root.talk.more + " MORE:  seele" : ""
                says: said ? page.m === "box" && root.wrong ? "Nothing was marked. The next call will tell you the same." : page.sub : ""
                strength: page.m === "open" ? Geo.ramp(page.t, page.w.one + 0.4, page.w.one + 0.8) * (root.lone ? 1 : 1 - Geo.ramp(page.t, page.w.ring - 0.3, page.w.ring)) : page.m === "last" ? page.first : 1
                who: page.chosen ? page.chosen.who : ""
                look: page.chosen && page.chosen.look ? page.chosen.look.length > 40 ? "seele" : page.chosen.look : ""
                readonly property var hang: ["ESC", "hang up, save nothing"]
                keys: page.m === "open" ? (page.t < page.w.one ? [] : [["ANY KEY", "show all at once"]]) : page.m === "box" ? (root.wrong ? [["ANY KEY", "close"]] : []) : page.m !== "read" ? []
                    : root.date ? [["ANY KEY", "close"]] : root.lone ? [["ENTER", "mark all as read"], hang]
                    : [["← →", "choose"], ["↑", root.near ? "back" : "closer"], ["ENTER", "mark all as read"], hang]
            }
            Item {              // no bar on this desktop: one line of our own
                visible: page.bar < 20; opacity: page.dark; width: parent.width; height: 44
                Mono { x: 24; base: 31; text: host.text().trim().toUpperCase() }
                Mono { x: parent.width - 24 - width; base: 31; text: Qt.formatTime(clock.date, "HH:mm"); color: Look.num }
                FileView { id: host; path: "/etc/hostname"; blockLoading: true; printErrors: false }
                SystemClock { id: clock; precision: SystemClock.Minutes }
            }
            Canvas {            // old-screen lines of the amber look
                y: page.bar; width: parent.width; height: parent.height - y; visible: Look.crt; opacity: page.dark
                onPaint: { const g = getContext("2d"); g.reset(); g.fillStyle = "rgba(0,0,0,0.25)"; for (let i = 0; i < height; i += 3) g.fillRect(0, i, width, 1) }
            }
        }
    }
}
