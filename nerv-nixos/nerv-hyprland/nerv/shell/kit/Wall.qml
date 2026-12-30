import QtQuick
import qs.kit
import "Geo.js" as Geo
// The desktop wall. Every shape and every number is a real reading from Sense.
//   left edge, above: the largest programs. left edge, below: the machine itself. All bars have one scale, the thin line stands at 100%.
//   middle: the three MAGI. right edge: clock and network.
Page {
    id: w
    property bool covered: false          // windows are on top: the words of the lists leave, the bars stay
    property bool hidden: false           // nothing of the wall can be seen: nothing is drawn again
    property bool full: true              // false on second monitors: the name and the clock only
    property bool red: s.alarms.length > 0
    property var pieces: []               // small views of other programs. Each one knows its own place.
    property var s: Sense.s
    property var task: Sense.task
    property var net: Sense.net
    readonly property bool move: Look.motion && !covered && !hidden && !Sense.onBattery
    readonly property bool dead: Sense.age >= Look.option("frozen.after")     // no reading comes any more
    readonly property bool strained: s.magi.indexOf("full") >= 0
    // Behind a terminal the wall steps back while you type, and comes back soon after the last key.
    property bool typing: false
    Timer { id: quiet; interval: 500; onTriggered: w.typing = false }
    Connections {
        target: Sense
        function onSChanged() { w.refresh() }
        function onTaskChanged() { w.refresh() }
        function onTyped() { if (w.covered && !w.hidden && Look.motion) { w.typing = true; quiet.restart() } }
        function onTalk(lines, end) { if (w.full && !w.hidden) debate.add(lines, end) }
    }
    function refresh() { if (!hidden) { s = Sense.s; task = Sense.task; net = Sense.net } }
    onHiddenChanged: { refresh(); if (hidden) debate.clear() }
    readonly property var said: debate.said
    Debate { id: debate; on: Look.motion; pause: w.covered || Sense.onBattery ? 125 : 66 }

    light: !covered ? 1 : typing ? Math.min(Look.typing, Look.behind) : Look.behind
    Behavior on light { enabled: Look.motion; NumberAnimation { duration: !w.covered ? 240 : w.typing ? 300 : 900; easing.type: Easing.InOutQuad } }

    // The most serious trouble at one place: "", yellow or red.
    function trouble(place, id) {
        const hit = l => (l || []).some(a => a.place === place && (!id || a.id.replace("soft ", "") === id));
        return hit(s.alarms) ? "red" : hit(s.warnings) ? "yellow" : "";
    }
    function hue(st, calm) { return dead ? Look.ink : st === "red" ? Look.alert : st === "yellow" ? Look.warn : calm }
    readonly property var words: ({ growth: "増殖", amnesia: "喪失", corruption: "破損", betrayal: "否定", meltdown: "過熱", runaway: "暴走" })
    property var before: null             // the reading before, for the movement of the memory
    // What one block shows. A red failure comes first, then the load, then a yellow failure.
    function block(i, talk) {
        const f = s.faults ? s.faults[i] : null, use = s.load ? [s.load.mem, s.load.gpu, s.load.cpu][i] : 0, l = s.magi[i], jam = i === 2 && trouble("cores", "cores") === "red";
        const word = i === 0 ? "記憶" : i === 2 ? "演算" : s.gpuKind === "graphics" ? "描画" : "記録", out = { u: use, word: Look.tr(word), num: Math.round(use * 100) + "%", hollow: dead };
        const load = (s.warnings || []).find(a => a.id === "load " + ["memory", "graphics", "cores"][i]);
        if (dead) { out.tint = Look.ink; return out }
        out.act = !move && !covered ? 0 : i === 0 ? Math.min(1, Math.abs(use - (w.last0 || use)) * 14 + 0.04) : use;
        if (f && words[f.kind] && (f.red || l === "low")) { out.kind = f.kind; out.much = f.much; out.word = Look.tr(words[f.kind]); out.tint = Look.word; out.edge = f.red ? 0.9 : 0; out.rim = Look.bad }
        else if (jam || l === "full") { out.kind = "full"; out.word = Look.tr("限界"); out.edge = 0.9; out.rim = Look.bad; out.num += load && load.waits ? " WAIT" : " IN USE" }
        else if (l === "high") { out.hot = 1; out.tint = Look.warn; out.head = Look.warn; out.num += " IN USE" }
        return Object.assign(out, talk, talk.talk || talk.rise ? { edge: Math.max(talk.talk || 0, talk.rise || 0, out.edge || 0), rim: out.rim || (talk.rise > 0.5 ? Look.ok : Look.line) } : {});
    }
    property real last0: 0
    onSChanged: { slow.value = s.load ? s.load.mem : 0 }
    QtObject { id: slow; property real value: 0; onValueChanged: Qt.callLater(() => w.last0 = value) }
    readonly property string title: red ? "警報" : (s.warnings || []).length ? "注意" : ""

    readonly property var marks: { const o = {}; (s.alarms || []).concat(s.warnings || []).forEach(a => { if (a.who) o[a.who.toLowerCase()] = a.red ? "red" : "yellow" }); return o }
    function bytes(n) { return n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : Math.round(n / 1e6) + " MB" }
    function lasts(b) { return b.minutes === null || b.minutes === undefined || !Look.option("battery.time") ? "" : Math.floor(b.minutes / 60) + ":" + String(b.minutes % 60).padStart(2, "0") }
    // The machine itself: [name, 0 to 1 or null, value, state, yellow mark, red mark, age]
    readonly property var parts: {
        const o = [], b = s.battery, old = s.old || {}, opt = k => Look.option(k);
        if (b) {
            const t = lasts(b), st = trouble("battery");
            o.push(["BATTERY", b.level / 100, b.level + "%" + (b.draining ? t && "   " + t + " LEFT" : b.charging ? t ? "   FULL IN " + t : "   CHARGING" : "   ON POWER"), st, opt("battery.yellow"), opt("battery.red"), old.BATTERY]);
        }
        s.disks.forEach(d => { const a = (s.alarms || []).concat(s.warnings || []).find(a => a.id.replace("soft ", "") === "disk " + d.name); o.push([d.name, d.use, Math.floor(d.use * 100) + "%" + (a && a.more && a.more.indexOf("+") >= 0 ? "   " + a.more.slice(a.more.indexOf("+")) : ""), a ? a.red ? "red" : "yellow" : "", opt("disk.yellow"), opt("disk.red"), 0]) });
        if (s.heat !== null && s.heat !== undefined) o.push(["HEAT", s.heat / 100, Math.round(s.heat) + " °C" + (s.heatFor ? "   " + s.heatFor + " OF " + opt("heat.after") + " S" : ""), trouble("heat"), opt("heat.yellow"), opt("heat.red"), old.HEAT]);
        if (s.fan !== null && s.fan !== undefined) o.push(["FAN", null, s.fan + " RPM", "", null, null, old.FAN]);
        return o;
    }
    // Things that are named only when something is wrong.
    readonly property var extras: {
        const o = (s.failed || []).slice(0, 2).map(n => [n.toUpperCase(), "FAILED"]);
        if ((s.failed || []).length > 2) o.push(["SERVICES", "+" + (s.failed.length - 2) + " FAILED"]);
        if (trouble("shield")) o.push(["FIREWALL", "OFF"]);
        if (s.days > 30) o.push(["SYSTEM", s.days + " DAYS"]);
        if (s.restart) o.push(["RESTART", "NEEDED"]);
        return o;
    }
    readonly property real floor: high - 14 - parts.length * 34 - 4       // the first line of the machine
    readonly property real still: covered ? 0 : 1                         // strength of the words that leave behind windows
    // Where the line to an alarm begins, in units of this page: [x, y, direction], or null.
    function anchor(a) {
        if (!a || covered || !full) return null;
        if (a.show === "memory") return [cx - 190 * k - 6, cy - 270 * k, -1];
        if (a.show === "drive" || a.show === "graphics") return [cx - 370 * k, cy + 306 * k, 0];
        const n = s.programs.slice(0, count).findIndex(p => a.who && p.name.toLowerCase() === a.who.toLowerCase());
        if (n >= 0) return [806, head + 49 + n * 38, 1];
        const m = parts.findIndex(p => p[0] === (a.show === "disk" ? a.act && a.act[2] : a.show.toUpperCase()));
        return m >= 0 ? [extras.length ? 846 : 646, floor + m * 34 + 15, 1] : a.show === "cores" ? [cx + 370 * k, cy + 306 * k, 0] : null;
    }
    property int few: 8                                                   // a large alarm needs room
    readonly property int count: Math.min(few, s.programs.length, Math.max(3, Math.floor((floor - 170 - head - 40) / 38)))

    component Edge: Item {      // one bar out of the left edge
        property real u: 0
        property color tint: Look.line
        property bool hollow: false
        property real strength: 0.7
        width: Math.max(3, Math.min(1, u) * 276); height: 18; opacity: hollow ? 0.6 : strength
        Rectangle { anchors.fill: parent; color: parent.hollow ? "transparent" : parent.tint; border { width: parent.hollow ? 1.2 : 0; color: Look.ink } }
    }

    Item {
        visible: w.full
        // ---- the programs ----
        Item {
            y: w.head
            Mono { x: 300; base: 18; text: "PROGRAM"; opacity: 0.85 * w.still }
            Mono { x: 660 - width; base: 18; text: "MEMORY"; opacity: 0.85 * w.still }
            Mono { x: 790 - width; base: 18; text: "CORES"; opacity: 0.85 * w.still }
            Rectangle { x: 276; y: 32; width: 1.2; height: w.count * 38; color: Look.line; opacity: 0.55 }
            Repeater {
                model: w.count
                Item {
                    id: r
                    required property int index
                    readonly property var p: w.s.programs[index] || ({ name: "", bytes: 0, share: 0, cores: 0 })
                    readonly property string mark: w.marks[p.name.toLowerCase()] || (index === 0 && w.trouble("memory", "load memory") ? "yellow" : "")
                    readonly property bool fresh: !mark && debate.active && p.name.toLowerCase() === (Sense.job || "").toLowerCase()
                    readonly property color tint: w.dead ? Look.ink : mark ? w.hue(mark) : fresh ? Look.ok : Look.ink
                    readonly property real tone: w.dead ? 0.45 : 1
                    y: 34 + index * 38
                    Edge { y: 6; u: r.p.share; hollow: w.dead; tint: r.mark || r.fresh ? r.tint : Look.line; strength: r.mark ? 0.95 : 0.7 }
                    Mono { x: 300; base: 23; width: 250; elide: Text.ElideRight; text: r.p.name.toUpperCase(); color: r.tint; opacity: r.tone * w.still }
                    Mono { x: 660 - width; base: 23; text: w.bytes(r.p.bytes); color: r.tint; opacity: r.tone * w.still }
                    Mono { x: 790 - width; base: 23; text: r.p.cores.toFixed(1); color: w.dead ? Look.ink : Look.num; opacity: r.tone * w.still }
                    // A program that starts, or that is too large, is joined to the block of the memory.
                    Item {
                        visible: !w.tall && w.still > 0 && !w.dead && (r.fresh && r.index < 3 || r.mark === "yellow" && r.index === 0)
                        readonly property real ex: w.cx - 190 * w.k
                        readonly property real ey: Math.max(15, w.cy - 250 * w.k - w.head - r.y)
                        Rectangle { x: 806; y: 15; height: 1.2; width: parent.ex - 60 - 806; color: r.tint; opacity: 0.8 }
                        Rectangle { x: parent.ex - 60; y: 15; height: 1.2; width: Math.hypot(44, parent.ey - 15); rotation: Math.atan2(parent.ey - 15, 44) * 180 / Math.PI; transformOrigin: Item.Left; antialiasing: true; color: r.tint; opacity: 0.8 }
                    }
                }
            }
        }
        // ---- the main task ----
        Item {
            visible: w.task !== null; y: w.floor - 70; opacity: w.still
            readonly property color mark: !w.task || w.task.load === "low" ? Look.ok : w.task.load === "high" ? Look.warn : Look.bad
            Mono { x: 24; base: -72; text: "CODE"; color: parent.mark; opacity: 0.75 }
            Word { x: 20; base: 0; size: 78; font.weight: Font.Medium; text: w.task ? w.task.code : ""; color: parent.mark }
            Mono { x: 300; base: -40; width: 500; elide: Text.ElideRight; text: w.task ? [w.task.file.toUpperCase(), w.task.memory, w.task.mode].join("   ") : ""; color: parent.mark; opacity: 0.9 }
            Mono { x: 300; base: -6; text: w.task ? "PRIORITY " + w.task.priority : ""; color: parent.mark; opacity: 0.75 }
        }
        // ---- the machine ----
        Item {
            y: w.floor
            Rectangle { x: 276; width: 1.2; height: w.parts.filter(p => p[1] !== null).length * 34; color: Look.line; opacity: 0.55 }
            Repeater {
                model: w.parts.length
                Item {
                    id: q
                    required property int index
                    readonly property var d: w.parts[index] || ["", 0, "", "", null, null, 0]
                    readonly property bool stale: d[6] >= Look.option("frozen.after")
                    readonly property color tint: w.hue(d[3], Look.ink)
                    readonly property bool plugged: d[0] === "BATTERY" && plug.running
                    y: index * 34
                    Edge { visible: q.d[1] !== null; y: 6; u: (q.d[1] || 0) * (q.plugged ? plug.grow : 1); hollow: w.dead || q.stale; tint: q.plugged ? Look.ok : q.d[3] ? q.tint : Look.line; strength: q.d[3] || q.plugged ? 1 : 0.7 }
                    Repeater {
                        model: w.dead || q.stale ? [] : [q.d[4], q.d[5]]
                        Rectangle { required property int index; required property var modelData; visible: modelData !== null && modelData !== undefined; x: 276 * Math.min(1.2, (modelData || 0) / 100) - 1; y: 2; width: 2; height: 26; color: index ? Look.alert : Look.warn; opacity: 0.95 }
                    }
                    Mono { x: 300; base: 23; width: 112; elide: Text.ElideRight; text: q.d[0]; font.weight: q.d[3] ? Font.DemiBold : Font.Normal; color: q.plugged ? Look.ok : q.stale ? Look.ink : q.tint; opacity: (q.stale || w.dead ? 0.6 : q.d[3] ? 1 : 0.85) * w.still }
                    Mono {
                        x: 420; base: 23; font.weight: q.d[3] ? Font.DemiBold : Font.Normal; color: q.plugged ? Look.ok : q.stale ? Look.warn : q.tint; opacity: (w.dead ? 0.6 : 1) * w.still
                        text: q.stale ? (q.d[6] >= Look.option("frozen.gone") ? "--" : q.d[2].split("   ")[0]) + "   " + Math.floor(q.d[6]) + " S OLD" : q.d[2]
                    }
                }
            }
            Repeater {
                model: w.extras.slice(0, Math.max(1, w.parts.length))
                Item {
                    required property int index
                    required property var modelData
                    y: (w.parts.length - Math.min(w.extras.length, w.parts.length) + index) * 34; opacity: w.still
                    Mono { x: w.tall ? 700 : 590; base: 23; width: 140; elide: Text.ElideRight; text: modelData[0]; color: w.hue("yellow"); opacity: w.dead ? 0.6 : 1 }
                    Mono { x: (w.tall ? 1010 : 830) - width; base: 23; text: modelData[1]; color: w.hue("yellow"); opacity: w.dead ? 0.6 : 1; font.weight: Font.DemiBold }
                }
            }
        }
        // The battery answers when you connect the charger.
        readonly property bool charging: !!(w.s.battery && w.s.battery.charging)
        property bool known: false
        onChargingChanged: { if (known && charging && w.move) plug.restart(); known = true }
        SequentialAnimation {
            id: plug
            property real grow: 1
            NumberAnimation { target: plug; property: "grow"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }
            PauseAnimation { duration: 4500 }
        }
        Magi {
            x: w.cx; y: w.cy; k: w.k
            live: Look.motion && !w.dead; asleep: w.hidden || !w.full
            pause: w.covered ? 500 : w.strained ? 500 : 200
            title: w.title ? Look.tr(w.title) : "MAGI"; tint: w.red ? Look.alert : w.title ? Look.warn : Look.line
            links: debate.links
            blocks: { debate.now; return [0, 1, 2].map(i => w.block(i, w.dead ? {} : debate.part(i))) }
        }
        Network { x: w.wide - 3; y: w.head + 104; data18: w.net; lost: w.trouble("network") !== ""; hollow: w.dead }
        Mono { x: w.wide - 24 - width; base: w.head + 274; text: w.trouble("network") ? "NETWORK LOST" : "NETWORK"; color: w.trouble("network") ? Look.warn : Look.info; opacity: (w.trouble("network") ? 1 : 0.85) * w.still }
    }
    Repeater { model: w.full ? w.pieces : []; Loader { required property var modelData; sourceComponent: modelData; onLoaded: item.wall = w } }
    Clock { x: w.wide - 22; y: w.head + 44; seconds: Look.motion && !w.hidden && !Sense.onBattery }
    Mono { x: w.wide - 24 - width; base: w.head + 80; text: w.dead && w.full ? "NO DATA " + Math.floor(Sense.age) + " S" : w.s.host.toUpperCase(); color: w.dead && w.full ? Look.warn : Look.ink; font.weight: w.dead ? Font.DemiBold : Font.Normal; opacity: 0.9 }
    Crt { width: w.wide; height: w.high; opacity: w.covered ? 0.5 : 1 }
}
