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
    // open: the opening · read: until a key · last: Enter, the stones go out · box: the line is closed
    property string mode: "open"
    property real t: 0
    property int sel: 0
    property bool near: false
    property real spoken: 0                 // seconds of this call
    property string ended: ""               // the line in the last box
    property string wrong: ""               // why saving failed
    property bool saved: false
    property bool band: false               // a large NERV alert is on the screen
    property bool slim: false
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
        stdout: StdioCollector { onStreamFinished: { try { const k = JSON.parse(text).kind; root.band = k === "band" } catch (e) { root.band = false } } }
    }
    Timer { interval: 700; repeat: true; running: Look.nerv && root.mode !== "box"; triggeredOnStart: true; onTriggered: if (!nerv.running) nerv.running = true }

    FrameAnimation {
        running: true
        onTriggered: {
            const d = Math.min(0.1, frameTime), m = root.mode;
            if (m !== "box") root.spoken += m === "open" && root.t < 1.6 ? 0 : d;
            if (m === "open") {
                if (root.band) return;
                // The kanji waits until the report is there. The box does not pretend to know more.
                if (!root.ready && root.t + d > 1) return;
                root.t += d;
                if (root.still ? root.ready : root.t >= root.when.read) root.toRead();
            } else {
                root.t += d;
                if (m === "last" && root.t > page.out + 1.6) root.toBox();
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
            // A page of at least 1920 x 1080. top: the bar above this window.
            readonly property real k: Math.min(win.screen.width / 1920, win.screen.height / 1080)
            readonly property real wide: win.screen.width / k
            readonly property real high: win.screen.height / k
            readonly property real bar: (win.screen.height - win.height) / k
            readonly property real head: Math.max(bar, 44)
            readonly property real dx: (wide - 1920) / 2
            readonly property real dy: (high - 1080) / 2
            width: wide; height: high; y: -bar * k; scale: k; transformOrigin: Item.TopLeft
            focus: true
            Keys.onPressed: e => root.press(e)
            Component.onCompleted: forceActiveFocus()
            HoverHandler { cursorShape: Qt.BlankCursor }

            readonly property string m: root.mode
            readonly property real t: root.t
            readonly property var w: root.when
            readonly property real out: root.lone ? 0.3 : 0.25 * root.n + 0.3
            readonly property real shrink: root.still || root.ended === "NOTHING SAVED" ? 0 : 0.3
            readonly property real boxEnd: shrink + (root.ended === "NOTHING SAVED" && !root.still ? 0.8 : 1.4) + 0.3
            // 0 = the box in the middle, 1 = the outline of the display
            readonly property real grow: m === "open" ? Geo.ease(Geo.ramp(t, 1.3, 1.6)) : m === "box" ? (shrink ? 1 - Geo.ease(Geo.ramp(t, 0, shrink)) : 0) : 1
            readonly property real dim: m === "open" ? Geo.ramp(t, 0, 0.3) : m === "box" && !root.wrong ? 1 - Geo.ramp(t, boxEnd - 0.3, boxEnd) : 1
            readonly property bool flash: m === "open" && t >= w.logo && t < w.one
            readonly property color frame: flash ? Look.dim : Look.line
            readonly property bool one: root.lone && m !== "open" || m === "open" && (t < w.ring || root.lone) || m === "last" && t >= out
            readonly property real first: m === "read" ? (root.lone ? 1 : 0)
                : m === "last" ? (root.lone && t < 0.3 ? 1 - Geo.ramp(t, 0, 0.25) : Geo.ramp(t, out, out + 0.2) * (1 - Geo.ramp(t, out + 1.25, out + 1.4)))
                : m === "open" ? Geo.ramp(t, w.one, w.one + 0.4) * (root.lone ? 1 : 1 - Geo.ramp(t, w.ring - 0.3, w.ring)) : 0
            property real close: root.near ? 1 : 0
            Behavior on close { enabled: !root.still; NumberAnimation { duration: 1100; easing.type: Easing.InOutCubic } }
            property real turn: root.sel
            Behavior on turn { enabled: !root.still; NumberAnimation { duration: root.near ? 900 : 1; easing.type: Easing.InOutCubic } }
            readonly property var cam: Geo.camera(one || !root.n ? 1 : root.n, 0, 0)
            readonly property var view: {
                if (one || !root.n || close === 0) return Geo.view(cam);
                const lo = Math.floor(turn), a = Geo.camera(root.n, lo, close), b = Geo.camera(root.n, Math.min(root.n - 1, lo + 1), close), q = turn - lo;
                const o = {}; for (const f in a) o[f] = a[f] + (b[f] - a[f]) * q;
                return Geo.view(o);
            }
            readonly property string sub: root.date ? (m === "box" ? "" : "The promised time has come. " + root.date.time + "." + (fits ? "" : "\n" + root.date.text.charAt(0).toUpperCase() + root.date.text.slice(1)))
                : !root.talk ? "" : m === "last" ? (t >= out ? "We will speak again." : "")
                : m === "box" ? "" : root.lone ? (m === "read" && t > 2.5 && root.talk.facts ? root.talk.facts : root.talk.opening)
                : m === "read" ? root.stones[root.sel].say : t < w.ring ? root.talk.opening : ""
            readonly property bool fits: root.date ? root.date.text.length <= 22 && root.date.text.split(" ").every(x => x.length <= 12) : true
            readonly property var own: {
                if (!root.date) return m === "last" || !root.talk || !root.rep.clear ? ["SOUND", "ONLY"] : ["ALL CLEAR"];
                if (!fits) return ["APPOINTMENT", root.date.time];
                const x = root.date.text.toUpperCase().split(" "); let a = x.shift();
                while (x.length && (a + " " + x[0]).length <= Math.max(11, x.join(" ").length)) a += " " + x.shift();
                return x.length ? [a, x.join(" ")] : [a];
            }
            readonly property string status: {
                const s = m === "read" && !root.lone ? root.stones[root.sel] : null, o = ["SEELE" + (s ? " 0" + (root.sel + 2) : page.one && page.first > 0 ? " 01" : "")];
                if (s) o.push((root.sel + 1) + " OF " + root.n);
                o.push(Geo.clock(root.spoken));
                if (s && s.look) o.push("LOOK : " + (s.look.length > 40 ? "seele" : s.look));
                if (s && root.talk.more) o.push("+" + root.talk.more + " : seele");
                return o.join("   ·   ");
            }

            Rectangle { y: page.bar; width: parent.width; height: parent.height; color: Qt.rgba(0, 0, 0, 0.65 * page.dim) }
            Rectangle { y: page.bar; width: parent.width; height: parent.height; color: Look.ground; opacity: page.grow }
            // The picture inside the display
            Item {
                id: inside
                x: 24; y: page.head + 12; width: page.wide - 48; height: page.high - 76 - y; clip: true
                visible: page.grow > 0; opacity: page.m === "open" ? Geo.ramp(page.t, 1.3, 1.6) : page.grow
                Rectangle { anchors.fill: parent; color: Look.black }
                Item {
                    x: page.dx - inside.x; y: page.dy - inside.y; width: 1920; height: 1080
                    opacity: root.band ? 0.25 : 1
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Repeater {
                        model: root.stones
                        Stone {
                            id: st
                            required property var modelData
                            required property int index
                            readonly property real go: page.m === "read" ? 1 : page.m === "last" ? 1 - Geo.ramp(page.t, 0.25 * index, 0.25 * index + 0.25) : page.m === "open" ? Geo.ramp(page.t, page.w.ring, page.w.ring + 0.5) : 0
                            readonly property real mine: page.w.talk + 0.7 * index
                            readonly property bool said: page.m !== "open" || page.t >= mine
                            readonly property bool now: page.m === "read" ? root.sel === index : page.m === "open" && page.t >= mine && page.t < mine + 0.7
                            view: page.view; place: Geo.place(index, root.n); number: "0" + (index + 2)
                            lines: said ? modelData.lines : ["SOUND", "ONLY"]
                            chosen: page.m === "read" && now; glow: now
                            solid: page.one ? 0 : go
                            property real power: now ? 1 : 0.35
                            property real letter: !said ? 0.45 : modelData.dark ? (now ? 0.8 : 0.6) : now ? 1 : 0.9
                            Behavior on power { enabled: !root.still; NumberAnimation { duration: 250 } }
                            Behavior on letter { enabled: !root.still; NumberAnimation { duration: 250 } }
                            light: modelData.dark ? 0 : solid * power
                            words: solid * letter
                        }
                    }
                    Stone { view: page.view; place: Geo.place(0, 1); number: "01"; lines: page.own; glow: true; solid: page.one ? page.first : 0; light: solid; words: solid }
                }
                Rectangle {     // near a stone, its foot fades out above the words
                    width: parent.width; height: 220; y: page.high - 240 - inside.y; opacity: page.close
                    gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(Look.black, 0) } GradientStop { position: 0.25; color: Look.black } }
                }
                Item {          // the emblem, alone on black
                    id: logo
                    readonly property real u: (page.t - page.w.logo) / page.w.show
                    x: page.wide / 2 - 300 - inside.x; y: page.dy + 190 - inside.y; width: 600; height: 600
                    opacity: page.flash && pic.status === Image.Ready ? (u < 0.3 ? u / 0.3 : u < 0.65 ? 1 : Geo.clamp((1 - u) / 0.35, 0, 1)) : 0
                    visible: opacity > 0
                    Image { id: pic; anchors.fill: parent; source: Look.logo; sourceSize: Qt.size(600, 600); mipmap: true; visible: !Look.tinted }
                    MultiEffect { anchors.fill: parent; source: pic; blurEnabled: true; blur: 0.7; blurMax: 48; colorization: Look.tinted ? 1 : 0; colorizationColor: Look.red; opacity: 0.9 }
                    MultiEffect { anchors.fill: parent; source: pic; visible: Look.tinted; colorization: 1; colorizationColor: Look.red }
                }
                TextMetrics { id: long; font.family: Look.wide; font.weight: Font.Medium; font.pixelSize: 34; text: page.sub }
                Text {
                    id: said
                    // The words must fit in two lines. Long ones get smaller first.
                    x: (parent.width - width) / 2; y: page.high - 188 - inside.y; height: 100
                    // Two lines of nearly the same length, not one word alone below.
                    width: long.advanceWidth > 1500 && page.sub.indexOf("\n") < 0 ? Math.min(1500, long.advanceWidth / 2 + 150) : 1500
                    text: page.sub; textFormat: Text.PlainText; color: Look.ink; opacity: (page.m === "open" ? Geo.ramp(page.t, page.w.one + 0.4, page.w.one + 0.8) * (root.lone ? 1 : 1 - Geo.ramp(page.t, page.w.ring - 0.3, page.w.ring)) : page.m === "last" ? page.first : 1) * (root.band ? 0.25 : 1)
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                    font.family: Look.wide; font.weight: Font.Medium; font.pixelSize: 34; fontSizeMode: Text.Fit; minimumPixelSize: 26
                    lineHeightMode: Text.ProportionalHeight; lineHeight: 1.08
                    style: Text.Outline; styleColor: "#c0000000"
                    renderType: Text.QtRendering; renderTypeQuality: Text.VeryHighRenderTypeQuality
                }
            }
            Frame {
                id: box
                function mix(a, b) { return a + (b - a) * page.grow }
                x: mix(page.wide / 2 - 460, 24); y: mix(page.high / 2 - 140, page.head + 12); width: mix(920, page.wide - 48); height: mix(260, page.high - 76 - page.head - 12)
                stroke: page.frame; line: mix(3, 2); fill: Qt.alpha(Look.ground, 1 - Geo.ramp(page.grow, 0, 0.6))
                opacity: page.m === "box" && !root.wrong ? 1 - Geo.ramp(page.t, page.boxEnd - 0.3, page.boxEnd - 0.1) : 1
                Item {
                    x: parent.width / 2 - 460; y: parent.height / 2 - 130; width: 920; height: 260
                    opacity: page.m === "open" ? 1 - Geo.ramp(page.grow, 0, 0.4) : page.m === "box" ? Geo.ramp(1 - page.grow, 0.6, 1) : 0
                    visible: opacity > 0
                    Word {
                        text: page.m === "box" ? Look.tr("終了") : root.date ? Look.tr("定刻") : page.t < 1.1 ? Look.tr("着信") : Look.tr("接続")
                        font.family: Look.kanji; font.weight: Font.Black; size: 120
                        x: (root.date && page.m === "open" ? 460 : 230) - width / 2; anchors.verticalCenter: parent.verticalCenter
                    }
                    Column {
                        visible: page.m === "open" && !root.date; x: 380; y: 28
                        // The first number appears when the report is there.
                        Word { text: "CODE: " + (root.talk ? root.talk.count : ""); size: 48; font.weight: Font.Bold; font.letterSpacing: 2; height: 58 }
                        Repeater {
                            model: ["FILE : SEELE", root.talk ? "EXTENSION : SINCE " + root.talk.since.toUpperCase() : "", "EX_MODE : SOUND ONLY", "PRIORITY : 01"]
                            Word { required property string modelData; required property int index; height: 34; font.letterSpacing: 2; width: 520; elide: Text.ElideRight; text: modelData.slice(0, Math.ceil(Geo.clamp(page.t / 0.7 * 3 - index * 0.5, 0, 1) * modelData.length)) }
                        }
                    }
                    Column {
                        visible: page.m === "box"; x: 380; width: 510; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Word { text: root.date && root.saved ? "APPOINTMENT CLOSED" : "CALL ENDED"; size: 52; font.weight: Font.Bold; font.letterSpacing: 2 }
                        Word { text: root.ended.toUpperCase(); size: 32; font.letterSpacing: 2; width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                    }
                }
            }
            Item {              // one line below the display
                y: page.high - 64; width: parent.width; height: 52
                opacity: page.m === "open" ? Geo.ramp(page.t, 1.45, 1.6) : page.m === "box" ? 0 : 1; visible: opacity > 0
                Rectangle {
                    id: tag
                    x: 34; width: 150; height: 40; anchors.verticalCenter: parent.verticalCenter; color: "transparent"; border { color: page.frame; width: 2 }
                    Word { text: Look.tr("通話中"); size: 26; font.family: Look.kanji; font.weight: Font.Black; color: page.frame; anchors.centerIn: parent }
                }
                Word { x: 206; width: hints.x - 226; elide: Text.ElideRight; text: page.status; font.letterSpacing: 1; color: page.frame; anchors.verticalCenter: parent.verticalCenter }
                Hints {
                    id: hints
                    x: page.wide - 34 - width; anchors.verticalCenter: parent.verticalCenter
                    readonly property var hang: ["ESC", "Hang up, save nothing"]
                    keys: page.m === "open" ? (page.t < page.w.one ? [] : [["ANY KEY", "Show all"]]) : page.m !== "read" ? [] : root.band ? [hang]
                        : root.date ? [["ANY KEY", "Close"]] : root.lone ? [["ENTER", "Mark as read"], hang]
                        : [["← →", "Choose"], ["↑", root.near ? "Back" : "Closer"], ["ENTER", "Mark all as read"], hang]
                }
            }
            Item {              // no bar on this desktop: one line of our own
                visible: page.bar < 20 && page.grow > 0; opacity: page.grow; width: parent.width; height: 44
                Word { x: 34; text: host.text().trim(); anchors.verticalCenter: parent.verticalCenter }
                Word { x: parent.width - 34 - width; text: Qt.formatTime(clock.date, "HH:mm"); anchors.verticalCenter: parent.verticalCenter }
                FileView { id: host; path: "/etc/hostname"; blockLoading: true; printErrors: false }
                SystemClock { id: clock; precision: SystemClock.Minutes }
            }
            Canvas {            // old-screen lines of the amber look
                y: page.bar; width: parent.width; height: parent.height - y; visible: Look.crt; opacity: page.grow
                onPaint: { const g = getContext("2d"); g.reset(); g.fillStyle = "rgba(0,0,0,0.25)"; for (let i = 0; i < height; i += 3) g.fillRect(0, i, width, 1) }
            }
        }
    }
}
