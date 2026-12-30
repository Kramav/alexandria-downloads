import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import Quickshell.Io
import Quickshell.Wayland
import qs.kit

// The wall, the alarms, the ways out, the settings, the power vote and the key sheet. One program, started by nerv-shell.service.
ShellRoot {
    id: root
    property string page: ""            // solve, settings or keys
    property string about: ""           // the alarm that the page "solve" is about
    property var binds: []
    property string power: ""           // the running power vote
    property var vote: null
    property var walls: ({})            // the wall of each screen, for the line to an alarm

    // Programs that are parts of this one, for example the music deck: /etc/nerv/shell/parts/NAME/Main.qml. A broken one is left out.
    property var parts: []
    property var pieces: []             // what they show on the wall
    FileView { path: Look.etc + "/parts.json"; blockLoading: true; printErrors: false; onLoaded: { try { root.parts = JSON.parse(text()) } catch (e) {} } }
    Variants {
        model: root.parts
        LazyLoader {
            required property string modelData
            active: true; source: Qt.resolvedUrl("parts/" + modelData + "/Main.qml")
            onItemChanged: if (item && item.piece) root.pieces = root.pieces.concat([item.piece])
        }
    }

    // Messages wait while the vote is on screen.
    function quiet(on) { Quickshell.execDetached(["swaync-client", on ? "--inhibitor-add" : "--inhibitor-remove", "nerv-vote"]) }
    onPowerChanged: quiet(power !== "")
    Component.onCompleted: quiet(false)

    // ---------- alarms (red) and warnings (yellow) ----------
    // A new alarm is large for 6 seconds, then a band over the bottom, and after 15 seconds a red row. Several large alarms stand
    // in a ring, the most urgent one first. Ignored ones are gone from the screen, but the wall stays red. An alarm that gets worse
    // comes back large. A minimized one says now and then that it is still there. Nothing here moves a window or the wall.
    property var events: []                     // reports from other programs, with an end: {id, kind, ends, ...}
    property var place: ({})                    // of each alarm: large, small or gone
    property var steps: ({})                    // of each alarm: the worst step so far
    property var times: ({})                    // of each alarm: how often it came large
    property var down: ({})                     // of each minimized alarm: {at, said}, for the reminders
    property var hidden: []                     // warnings that you took away with Super+I
    property string cur: ""                     // the alarm on the screen
    property real rest: 0                       // seconds until it minimizes itself
    property real guard: 0                      // seconds in which Return still belongs to your program
    property real z: 1                          // 1 large, 0 a band
    readonly property var list: Sense.s.alarms.concat(events.filter(e => e.kind === "band"))
    readonly property var ring: list.filter(a => place[a.id] === "large")
    readonly property var small: list.filter(a => place[a.id] === "small").map(a => a.id)
    readonly property var soft: Sense.s.warnings.concat(events.filter(e => e.kind !== "band")).filter(a => hidden.indexOf(a.id) < 0)
    readonly property var rows: soft.filter(a => cleared[a.id]).map(a => a.id)
    readonly property var alarm: ring.find(a => a.id === cur) || null
    readonly property bool shows: ring.length > 0 && power === "" && page === ""
    function find(id) { return list.find(a => a.id === id) || soft.find(a => a.id === id) || null }
    // What Super+A does when no large alarm is there, and which row Super+I takes away.
    readonly property string aim: (reminding ? [reminding] : []).concat(small, rows).find(id => { const a = find(id); return a && a.act }) || ""
    readonly property string last: small.length ? small[small.length - 1] : rows.length ? rows[rows.length - 1] : ""

    onListChanged: {
        const next = {}, worst = {}, n = {}, came = [];
        list.forEach(a => {
            const step = a.step || 0, fresh = !place[a.id], worse = !fresh && step > (steps[a.id] || 0);
            if (fresh || worse) came.push(a);
            next[a.id] = fresh || worse ? "large" : place[a.id];
            worst[a.id] = fresh ? step : Math.max(step, steps[a.id] || 0);
            n[a.id] = (fresh ? 0 : times[a.id] || 1) + (fresh || worse ? 1 : 0);
        });
        const gone = Object.keys(place).some(id => !next[id]);
        steps = worst;
        if (!came.length && !gone) return;
        times = n; place = next;
        if (reminding && !next[reminding]) reminding = "";
        if (came.length) { sharing.running = true; if (Look.sound) Quickshell.execDetached(["nerv-sound"]) }
        const big = list.filter(a => next[a.id] === "large");      // "ring" may still be the one before
        if (!big.some(a => a.id === cur)) { old = null; go(big.length ? big[0].id : "", true) }
    }
    function said(a) { const n = a ? times[a.id] || 1 : 1; return n < 2 ? "" : n === 2 ? "SECOND TIME" : n === 3 ? "THIRD TIME" : n + " TIMES" }
    // Shows this alarm. fresh: you did not ask for it, so Return first belongs to your program for five seconds.
    function go(id, fresh) { cur = id; rest = 15; reminding = ""; shrink.stop(); z = 1; if (fresh) guard = 5; if (id) { shrink.start(); if (Look.motion) comes.restart(); else come = 1 } arm() }
    SequentialAnimation { id: shrink; PauseAnimation { duration: 6000 } NumberAnimation { target: root; property: "z"; to: 0; duration: Look.motion ? 1000 : 1; easing.type: Easing.InOutCubic } }
    property real come: 1
    NumberAnimation { id: comes; target: root; property: "come"; from: 0; to: 1; duration: 250; easing.type: Easing.OutCubic }

    // One clock for the motion of an alarm that leaves: 0 to 1.
    property var old: null
    property string how: ""                     // go, minimize or ignore
    property int dir: 1
    property real oldZ: 1
    property real p: 1
    NumberAnimation { id: motion; target: root; property: "p"; from: 0; to: 1; onFinished: root.old = null }
    function move(a, kind, way) {
        how = kind; dir = way; oldZ = z; old = Look.motion ? a : null;
        if (Look.motion) { motion.duration = kind === "go" ? 520 : 420; motion.restart() } else { motion.stop(); p = 1 }
    }
    function answer(kind, self) {
        const a = alarm, i = ring.indexOf(a);
        if (!a) return;
        const next = ring.length > 1 ? ring[(i + 1) % ring.length].id : "";
        log(a, "critical");
        move(a, kind, 1);
        if (kind === "minimize") down = Object.assign({}, down, { [a.id]: { at: Date.now(), said: 0 } });
        place = Object.assign({}, place, { [a.id]: kind === "minimize" ? "small" : "gone" });
        go(next, self);
    }
    function turn(way) {
        if (ring.length < 2 || old && p < 0.6) return;
        const i = ring.indexOf(alarm); move(alarm, "go", way);
        go(ring[(i + way + ring.length) % ring.length].id, false);
    }
    function open(id) { place = Object.assign({}, place, { [id]: "large" }); old = null; guard = 0; go(id, false) }
    Timer {
        interval: 125; repeat: true; running: root.shows
        onTriggered: { root.guard = Math.max(0, root.guard - 0.125); root.rest -= 0.125; if (root.rest <= 0) root.answer("minimize", true) }
    }
    // The Return key is on only while it can answer. Hyprland also switches it off by itself (hyprland.lua).
    readonly property bool returns: shows && guard <= 0
    onReturnsChanged: arm()
    function arm() { Quickshell.execDetached(["hyprctl", "eval", "nerv_return(" + (returns ? Math.ceil(rest) + 1 : 0) + ")"]) }

    // A minimized alarm that is still there grows to the band again for five seconds.
    property string reminding: ""
    property string reminder: ""
    Timer { id: enough; interval: 5000; onTriggered: root.reminding = "" }
    Timer {
        interval: 1000; repeat: true; running: root.small.length > 0
        onTriggered: {
            if (root.ring.length || root.power || root.page || root.reminding || root.call) return;
            const first = Look.option("remind.first"), every = Look.option("remind.every"), now = Date.now();
            const id = root.small.find(id => { const d = root.down[id]; if (!d || first === null || d.said && every === null) return false; return now - d.at >= (first + d.said * (every || 0)) * 60000 });
            if (!id) return;
            const d = root.down[id];
            root.reminder = "STILL HERE AFTER " + Math.round((now - d.at) / 60000) + " MIN";
            root.down = Object.assign({}, root.down, { [id]: { at: d.at, said: d.said + 1 } });
            sharing.running = true; root.reminding = id; enough.restart();
        }
    }

    // Other people may see the screen. Then the rows of warnings wait, and an alarm names no program.
    property bool shared: true
    property var cleared: ({})                  // warnings that may be shown by name, and since when
    readonly property string names: soft.map(a => a.id).join()
    onNamesChanged: { const c = {}; soft.forEach(a => { if (cleared[a.id]) c[a.id] = cleared[a.id] }); cleared = c; sharing.running = true }
    Connections { target: Sense; function onSChanged() { if (root.hidden.some(id => !Sense.s.warnings.some(a => a.id === id))) root.hidden = root.hidden.filter(id => Sense.s.warnings.some(a => a.id === id)) } }
    Process {
        id: sharing; command: ["nerv-sense", "--shared"]
        onExited: code => {
            root.shared = code === 0;
            if (root.shared) { root.cleared = {}; return }
            const c = {};
            root.soft.forEach(a => { if (!root.cleared[a.id] && a.act && a.id.indexOf("load ") && a.id.indexOf("soft ")) root.log(a, "low"); c[a.id] = root.cleared[a.id] || Date.now() });
            root.cleared = c;
        }
    }
    Timer { interval: 5000; repeat: true; running: root.soft.length > 0 || root.ring.length > 0; onTriggered: sharing.running = true }
    // Yellow rows lie over your window, so they leave after 15 seconds. The bar keeps the name. Red rows stay.
    property double second: Date.now()
    Timer { interval: 1000; repeat: true; running: root.rows.length > 0; onTriggered: root.second = Date.now() }
    readonly property var brief: rows.filter(id => second - cleared[id] < 15000)
    // Only for the list of messages: swaync.json shows no pop-up for this category.
    function log(a, how) { Quickshell.execDetached(["notify-send", "-u", how, "-a", "NERV", "-c", "nerv.log", a.text || a.title]) }
    // A report of another program is old news after a while.
    Timer { interval: 1000; repeat: true; running: root.events.length > 0; onTriggered: { const now = Date.now(); if (root.events.some(e => e.ends < now)) root.events = root.events.filter(e => e.ends >= now) } }
    // A call of SEELE needs the whole screen: the rows wait until it ends. A large alarm still comes at once.
    property bool call: false
    property bool rings: false          // its band lies at the bottom, so the rows stand above it
    Connections { target: Hyprland; function onRawEvent(e) { if (e.data === "seele-call") root.call = e.name === "openlayer"; else if (e.data === "seele-ring") root.rings = e.name === "openlayer" } }
    function advice(a) { return !a ? "" : shared && a.act && a.act[0] === "close" ? "CLOSE THE PROGRAM" : a.advice || "" }
    // Super+A: the list of ways out, or the one thing that the advice names.
    function act(a) {
        if (!a || !a.act) { Quickshell.execDetached(["notify-send", "-u", "low", "-a", "NERV", "No action is waiting"]); return }
        if (a.act[0] === "solve") { about = a.id; page = "solve" } else Quickshell.execDetached(["nerv-act"].concat(a.act));
    }

    IpcHandler {
        target: "nerv"
        function keys(): void { binds.running = true; root.page = root.page === "keys" ? "" : "keys" }
        function settings(): void { root.page = root.page === "settings" ? "" : "settings" }
        function event(json: string): void { try { const a = JSON.parse(json); if (a.id && a.text) { a.ends = Date.now() + (a.kind === "band" ? 60000 : 10000); root.events = root.events.filter(e => e.id !== a.id).concat([a]) } } catch (e) {} }
        function act(): void {
            if (root.page === "solve") { root.page = ""; return }
            const big = root.shows ? root.alarm : null, a = big || root.find(root.aim);
            if (big && big.act) root.answer("minimize", false);
            root.act(a);
        }
        function level(what: string, level: int, mute: bool): void { root.level = { what: what, level: level, mute: mute }; root.leveled = true; fades.restart() }
        function minimize(): void { if (root.returns) root.answer("minimize", false) }
        function ignore(): void {
            if (root.shows) root.answer("ignore", false);
            else if (root.small.length) { root.place = Object.assign({}, root.place, { [root.reminding || root.last]: "gone" }); root.reminding = "" }
            else if (root.last) root.hidden = root.hidden.concat([root.last]);
        }
        function next(): void { root.turn(1) }
        function before(): void { root.turn(-1) }
        function power(kind: string): string {
            if (["off", "restart", "sleep"].indexOf(kind) < 0) return "unknown";
            root.page = ""; if (!root.power) root.power = kind;
            return "voting";
        }
        function state(): string {
            const s = Sense.s, wall = Object.values(root.walls).find(w => w && w.full);
            return JSON.stringify({ look: Look.look, frame: "" + Look.line, clock: Look.clock, script: Look.chinese ? "chinese" : "japanese", lines: Look.crt, motion: Look.motion, glass: Look.glass, behind: Look.behind, typing: Look.typing,
                alarm: root.alarm ? root.alarm.text : "", kind: root.alarm ? "band" : "", line: root.alarm ? root.alarm.line || "" : "", said: root.said(root.alarm), z: root.z, advice: root.advice(root.alarm), ring: root.ring.map(a => a.id), small: root.small, red: root.list.length > 0,
                rows: root.rows, brief: root.brief, reminding: root.reminding, warnings: root.soft.map(a => a.id), call: root.call, waiting: root.soft.length - root.rows.length, guard: root.guard, returns: root.returns, keys: root.page === "keys", page: root.page, level: root.level, permit: polkit.isActive ? polkit.flow.message : "", agent: polkit.isRegistered,
                task: Sense.task, magi: s.magi, faults: (s.faults || []).map(f => f ? f.kind : ""), signals: s.signals, programs: s.programs, parts: wall ? wall.parts : [], extras: wall ? wall.extras : [], talk: wall ? wall.said : [], age: Sense.age, old: s.old,
                typed: wall ? wall.typing : false, light: wall ? wall.light : 1, options: s.options, vote: root.vote ? root.vote.state() : null })
        }
    }
    Process {
        id: binds; command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { root.binds = JSON.parse(text).filter(b => b.description) } catch (e) {} } }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            readonly property var mon: Hyprland.monitorFor(modelData)
            readonly property var space: mon ? mon.activeWorkspace : null
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "nerv-wall"
            color: Look.bg
            mask: Region {}
            Wall {
                id: wall
                anchors.fill: parent
                red: root.list.length > 0
                few: root.shows && root.z > 0.02 ? 4 : 8
                pieces: root.pieces
                full: Quickshell.screens[0] === win.modelData && root.power === ""      // never two MAGI at once
                covered: win.space ? win.space.toplevels.values.length > 0 : false
                hidden: covered && (!Look.glass || win.space.hasFullscreen) || root.power !== ""
                Component.onCompleted: root.walls = Object.assign({}, root.walls, { [win.modelData.name]: wall })
                Component.onDestruction: root.walls = Object.assign({}, root.walls, { [win.modelData.name]: null })
            }
        }
    }
    // The line under the bar takes the worst color.
    Variants {
        model: root.list.length || Sense.s.signals.length || Sense.age ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; left: true; right: true }
            margins.top: 42; implicitHeight: 3
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "nerv-rule"
            color: root.list.length ? Look.alert : Look.warn
            mask: Region {}
        }
    }
    // The rows at the bottom. They lie over the windows, and no window changes its size for them.
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: rw
            required property var modelData
            readonly property real k: page.unit
            readonly property var mon: Hyprland.monitorFor(modelData)
            readonly property bool covered: mon && mon.activeWorkspace ? mon.activeWorkspace.toplevels.values.length > 0 : false
            // At most the two newest warnings. The first row counts the others.
            readonly property var yellow: covered ? root.brief : root.brief.filter(id => id.indexOf("event ") === 0)
            readonly property var ids: root.call || root.reminding || root.shows && root.z < 0.98 ? [] : root.small.slice(0, 6).concat(yellow.slice(-2))
            screen: modelData
            visible: ids.length > 0 && root.power === ""
            anchors { bottom: true; left: true; right: true }
            margins.bottom: root.rings ? 118 * k : 0
            implicitHeight: Math.max(1, ids.length * 46 * k)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "nerv-rows"
            color: "transparent"
            Page { id: page; width: rw.modelData.width; height: rw.modelData.height; visible: false }
            Item {
                width: rw.width / rw.k; height: rw.height / rw.k; scale: rw.k; transformOrigin: Item.TopLeft
                Repeater {
                    model: rw.ids
                    Notice {
                        required property string modelData
                        required property int index
                        width: parent.width; y: index * 46
                        a: root.find(modelData); alarm: root.small.indexOf(modelData) >= 0
                        act: modelData === root.aim && !root.ring.length ? (a && a.act && a.act[0] === "solve" ? "solve" : root.advice(a)) : ""
                        hides: modelData === root.last && !root.ring.length
                        more: rw.yellow.length > 2 && modelData === rw.yellow[rw.yellow.length - 2] ? rw.yellow.length - 2 : 0
                        onClicked: root.open(modelData)
                    }
                }
            }
        }
    }
    // The alarm. It lies on top of everything and moves nothing. Only the alarm itself takes clicks.
    Variants {
        model: root.shows || root.old !== null && root.p < 1 || root.reminding !== "" ? Quickshell.screens : []
        PanelWindow {
            id: aw
            required property var modelData
            readonly property int at: root.ring.indexOf(root.alarm)
            readonly property bool many: root.shows && root.ring.length > 1 && root.z > 0.5
            readonly property real fit: many ? (sheet.wide - 84) / sheet.wide : 1
            readonly property var wall: root.walls[modelData.name] || null
            readonly property real e: 1 - Math.pow(1 - root.p, 3)
            readonly property var still: root.find(root.reminding)
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-alarm"
            color: "transparent"
            mask: Region { item: root.shows || root.reminding ? zone : none }
            Item { id: none }
            Item { id: zone; width: parent.width; y: (root.shows ? now.y0 : sheet.high - 190) * sheet.unit; height: (root.shows ? now.tall : 190) * sheet.unit }
            component Side: Item {
                id: side
                property var a: null
                property bool after: true
                visible: a !== null; width: 42; height: now.tall * aw.fit; y: now.y0 + now.tall * (1 - aw.fit) / 2; x: after ? sheet.wide - 42 : 0
                Rectangle { anchors.fill: parent; color: Look.alert }
                Word { anchors.centerIn: parent; rotation: side.after ? -90 : 90; width: side.height - 20; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 14; elide: Text.ElideRight; size: 26; font.weight: Font.Bold; font.letterSpacing: 2; color: Look.bg; text: side.a ? side.a.title || side.a.text : "" }
                MouseArea { anchors.fill: parent; onClicked: root.turn(side.after ? 1 : -1) }
            }
            Page {
                id: sheet
                anchors.fill: parent
                Rectangle { visible: root.shows; y: sheet.roof; width: sheet.wide; height: sheet.high - sheet.roof; color: "black"; opacity: (0.18 + 0.42 * root.z) * root.come }
                Item {      // the one that leaves
                    visible: root.old !== null
                    width: sheet.wide; height: sheet.high
                    x: root.how === "go" ? -sheet.wide * root.dir * aw.e : root.how === "ignore" ? -(sheet.wide + 100) * root.p * root.p : 0
                    y: root.how === "minimize" ? (sheet.high - before.y0) * aw.e : 0
                    Face { id: before; page: sheet; a: root.old; near: root.oldZ; hush: root.shared }
                }
                Item {
                    visible: root.shows
                    width: sheet.wide; height: sheet.high; scale: aw.fit
                    transformOrigin: Item.Center; opacity: root.come
                    x: root.old !== null && root.how === "go" ? sheet.wide * root.dir * (1 - aw.e) : 0
                    transform: Translate { y: (now.y0 + now.tall / 2 - sheet.high / 2) * (1 - aw.fit) }
                    Face {
                        id: now
                        page: sheet; a: root.alarm; near: root.z; count: root.ring.length; at: aw.at; guard: Math.ceil(root.guard); hush: root.shared; more: root.said(root.alarm)
                        from: aw.many || !aw.wall || !root.alarm ? null : aw.wall.anchor(root.alarm)
                        onDid: what => { if (what === "act") { const a = root.alarm; root.answer("minimize", false); root.act(a) } else root.answer(what, false) }
                    }
                }
                Side { visible: aw.many; a: root.ring.length > 1 ? root.ring[(aw.at + 1) % root.ring.length] : null }
                Side { visible: aw.many && root.ring.length > 2; after: false; a: root.ring.length > 2 ? root.ring[(aw.at - 1 + root.ring.length) % root.ring.length] : null }
                Face {
                    id: again
                    visible: root.reminding !== "" && !root.shows
                    page: sheet; a: aw.still; near: 0; hush: root.shared; more: root.reminder; quiet: true
                    transform: Translate { id: rise; Component.onCompleted: if (Look.motion && root.reminding !== "") up.start(); NumberAnimation on y { id: up; running: false; from: 144; to: 0; duration: 400; easing.type: Easing.OutCubic } }
                    onDid: what => { const a = aw.still; if (what === "act") root.act(a); else if (what === "ignore") root.place = Object.assign({}, root.place, { [a.id]: "gone" }); root.reminding = "" }
                }
            }
        }
    }
    // Volume and brightness, for one and a half seconds after the last key.
    property var level: null
    property bool leveled: false
    Timer { id: fades; interval: 1500; onTriggered: { root.leveled = false; ends.restart() } }
    Timer { id: ends; interval: 300; onTriggered: if (!root.leveled) root.level = null }
    LazyLoader {
        active: root.level !== null
        PanelWindow {
            id: lw
            screen: root.here
            readonly property real k: Math.max(0.6, Math.min(screen.width / 1920, screen.height / 1000))
            anchors { top: true; right: true }
            margins.top: screen.height * 0.46
            implicitWidth: 420 * k; implicitHeight: 150 * k
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-level"
            color: "transparent"
            mask: Region {}
            Level { scale: lw.k; transformOrigin: Item.TopLeft; what: root.level ? root.level.what : ""; level: root.level ? root.level.level : 0; mute: root.level ? root.level.mute : false; Component.onCompleted: shown = Qt.binding(() => root.leveled) }
        }
    }
    // A program asks for the rights of the administrator.
    PolkitAgent {
        id: polkit
        onAuthenticationRequestStarted: { const mine = flow.identities.find(i => i.string === Quickshell.env("USER")); if (mine) flow.selectedIdentity = mine }
    }
    LazyLoader {
        active: polkit.isActive
        PanelWindow {
            screen: root.here
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-permit"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"
            Permit { anchors.fill: parent; flow: polkit.flow }
        }
    }
    readonly property var here: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0]
    LazyLoader {
        active: root.power !== ""
        PanelWindow {
            screen: root.here
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-vote"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: Look.bg
            Vote {
                anchors.fill: parent; kind: root.power
                Component.onCompleted: root.vote = this
                Component.onDestruction: root.vote = null
                onClosed: root.power = ""
            }
        }
    }
    // Solve, settings and the key sheet.
    LazyLoader {
        active: root.page !== ""
        PanelWindow {
            screen: root.here
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "nerv-keys"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"
            Loader {
                anchors.fill: parent; focus: true
                sourceComponent: root.page === "solve" ? solve : root.page === "settings" ? settings : sheetPage
            }
        }
    }
    Component { id: solve; Solve { a: root.find(root.about) || root.kept; onClosed: root.page = ""; onRan: root.page = "" } }
    property var kept: null             // the alarm of the page "solve", also after it has ended
    onAboutChanged: kept = find(about)
    Component { id: settings; Settings { onClosed: root.page = "" } }
    Component { id: sheetPage; Sheet { binds: root.binds; onClosed: root.page = "" } }
}
