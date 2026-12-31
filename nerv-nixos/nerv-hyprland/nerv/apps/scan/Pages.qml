import QtQuick
import qs.kit
// Three pages: what to scan, the map, and one device. Escape goes one step back.
FocusScope {
    id: s
    property var scan
    property var app
    focus: true
    function rest() { hands.forceActiveFocus() }     // no line is open: the letters are keys again
    Item { id: hands }
    property bool rows: false                       // the list instead of the map
    property int door: 0
    readonly property var host: scan.host
    readonly property var port: host && host.ports[Math.min(door, host.ports.length - 1)] || null
    readonly property var names: ["Who is there", "Quick look", "Programs", "Everything", "Your own command"]
    readonly property var tells: ["Only finds devices. No ports.", "The 100 most common ports of each device.", "The 1000 most common ports, and which program answers there.", "All 65535 ports, programs and system. Asks for your password. Slow.", "Write the options and the address, as after the word nmap."]
    readonly property var codes: ["nmap -sn", "nmap -F -T4", "nmap -sV -T4", "nmap -p- -sV -O -T4", "nmap ..."]
    function when(t) { const d = new Date(t * 1000), n = new Date(); return d.toDateString() === n.toDateString() ? Qt.formatDateTime(d, "'today' hh:mm") : Qt.formatDateTime(d, "d MMM") }
    function clock(n) { return Math.floor(n / 60) + ":" + ("0" + Math.floor(n % 60)).slice(-2) }
    function tone(h) { return h.ports.some(p => p.risk) ? "bad" : !h.done && scan.works ? "warn" : h.ports.length > 1 ? "line" : "ok" }
    function hue(h) { return Look[tone(h)] }

    Connections { target: s.scan; function onPageChanged() { s.settle() } function onAtChanged() { s.door = 0 } }
    Component.onCompleted: settle()
    function settle() { if (scan.page === "aim") aim.all(); else s.rest() }
    function act(k) {
        if (k === "ESC") { if (scan.page === "door") scan.page = "map"; else if (scan.page === "map" && scan.works) scan.stop(); else if (scan.page === "map") scan.page = "aim"; else app.open = false }
        else if (k === "ENTER") { if (scan.page === "aim") scan.start(); else if (scan.page === "map" && host) scan.page = "door" }
        else if (k === "TAB") rows = !rows;
        else if (k === "N") { if (!scan.works) scan.page = "aim" }
        else if (k === "C") scan.copy((scan.page === "door" ? again : scan.commands.join("\n")).replace("(the devices found)", scan.target))
        else if (k === "R" && host && !scan.works) { scan.target = host.ip; scan.depth = 2; scan.start() }
    }
    readonly property string again: host ? "nmap -sV -T4 " + host.ip : ""
    Keys.onPressed: e => {
        e.accepted = true;
        const p = scan.page, n = { [Qt.Key_Escape]: "ESC", [Qt.Key_Return]: "ENTER", [Qt.Key_Enter]: "ENTER", [Qt.Key_Tab]: "TAB" }[e.key];
        if (n) { if (!e.isAutoRepeat) act(n) }
        else if (e.key === Qt.Key_Up || e.key === Qt.Key_Down || (p === "map" && (e.key === Qt.Key_Left || e.key === Qt.Key_Right))) {
            const d = e.key === Qt.Key_Up || e.key === Qt.Key_Left ? -1 : 1;
            if (p === "aim") scan.depth = Math.max(0, Math.min(4, scan.depth + d));
            else if (p === "map") scan.next(d);
            else if (host) door = Math.max(0, Math.min(host.ports.length - 1, door + d));
        }
        else if (p !== "aim" && !e.isAutoRepeat && ["N", "C", "R"].indexOf(e.text.toUpperCase()) >= 0) act(e.text.toUpperCase());
        else e.accepted = false;
    }

    // ---------- 1: what to scan ----------
    Board {
        visible: s.scan.page === "aim"; anchors.fill: parent
        title: "New scan"; note: s.scan.home.net ? "your network " + s.scan.home.net : s.scan.known ? "no network" : ""
        advice: !s.scan.home.ready ? "nmap is not installed." : s.scan.plan.bad || "Scan only what is yours, or what you may scan in writing."; tone: s.scan.plan.bad || !s.scan.home.ready ? Look.bad : Look.warn
        keys: [["ENTER", "Start"], ["UP DOWN", "Depth"], ["ESC", "Close"]]
        onPress: k => s.act(k)
        Mono { size: 19; text: s.scan.depth === 4 ? "YOUR COMMAND" : "WHAT DO YOU WANT TO LOOK AT?" }
        Field {
            id: aim
            y: 34; mono: s.scan.depth === 4; hint: s.scan.depth === 4 ? "-sV -p 1-1000 192.168.1.20" : "an address, a name or a network"; tint: s.scan.plan.bad ? Look.bad : Look.line
            count: { const n = s.scan.plan.addresses; return s.scan.depth === 4 ? "" : n === null || n === undefined ? "" : n === 1 ? "one address" : (s.scan.target === s.scan.home.net ? "your network, " : "") + n + " addresses" }
            text: s.scan.target
            onTyped: s.scan.target = text
        }
        Mono { y: 112; size: 19; text: "HOW DEEP?" }
        Column {
            y: 142; width: parent.width
            Repeater {
                model: 5
                Pick {
                    required property int index
                    height: Math.min(86, (parent.parent.height - 150) / 5)
                    mark: String(index + 1); name: s.names[index]; more: s.tells[index]; code: s.codes[index]; on: s.scan.depth === index
                    onClicked: { s.scan.depth = index; aim.take() }
                }
            }
        }
        facts: Column {
            width: parent.width; spacing: 4
            Item { width: parent.width; height: 150; Title { anchors.centerIn: parent; size: 92; text: Look.tr("走査") } }
            Mono { size: 19; text: "SCANS BEFORE"; visible: s.scan.home.before.length > 0 }
            Repeater { model: s.scan.home.before.slice(0, 5); Fact { id: past; required property var modelData; name: modelData.target; value: s.when(modelData.time); MouseArea { anchors.fill: parent; onClicked: s.scan.open(past.modelData.time) } } }
            Item { width: 1; height: 20 }
            Mono { size: 19; text: "THE COMMAND" }
            Repeater { model: s.scan.plan.commands; Mono { required property string modelData; width: parent.width; wrapMode: Text.Wrap; size: 19; text: modelData; color: Look.ink } }
            Word { width: parent.width; wrapMode: Text.Wrap; topPadding: 14; size: 23; font.weight: Font.Medium; opacity: 0.85; text: "This is exactly what runs. The result stays on this computer." }
        }
    }

    // ---------- 2: the map ----------
    Board {
        id: two
        visible: s.scan.page === "map"; anchors.fill: parent
        title: s.scan.target; note: s.names[s.scan.depth].toLowerCase()
        advice: s.scan.note || (s.scan.works ? "nmap often answers for several devices at once, so the map can fill in jumps." : s.scan.hosts.length ? "The number counts open doors (ports). Red: a door that should not be open to all." : "Nobody answered. A device can also stay silent on purpose.")
        tone: s.scan.state === "no" ? Look.warn : Look.line
        keys: [["ARROWS", "Device"], ["ENTER", "Open it"], ["TAB", s.rows ? "Map" : "List"], ["C", "Copy"]].concat(s.scan.works ? [["ESC", "Stop"]] : [["N", "New scan"], ["ESC", "Back"]])
        onPress: k => s.act(k)
        Item {
            id: map
            anchors.fill: parent; visible: !s.rows
            readonly property real cx: width / 2
            readonly property real cy: height / 2
            readonly property var others: s.scan.hosts.filter(h => !h.me)
            readonly property int most: 12                             // more names do not fit around you: the others stand in the list only
            readonly property bool many: others.length > most
            // The devices with a risky door first, then those with the most doors, but in the ring they stand by address.
            readonly property var places: {
                const weight = h => (h.ip === s.scan.at ? 1e6 : 0) + (h.router ? 1e5 : 0) + (h.ports.some(p => p.risk) ? 1e4 : 0) + h.ports.length;
                const all = others.slice().sort((a, b) => weight(b) - weight(a)).slice(0, most), ring = others.filter(h => !h.router && all.indexOf(h) >= 0), out = [];
                ring.forEach((h, i) => { const a = -Math.PI / 2 + Math.PI / Math.max(1, ring.length) * (2 * i + (ring.length > 1 ? 1 : 0)); out.push({ h: h, x: cx + Math.min(width / 2 - 176, 440) * Math.cos(a), y: cy + (height / 2 - 62) * Math.sin(a) }) });
                all.filter(h => h.router).forEach(h => out.push({ h: h, x: cx - Math.min(170, width * 0.2), y: cy }));
                return out;
            }
            Canvas {
                id: net
                anchors.fill: parent
                property var p: map.places; property color c: Look.line; property string at: s.scan.at
                onPChanged: requestPaint(); onCChanged: requestPaint(); onAtChanged: requestPaint(); onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
                onPaint: {
                    const g = getContext("2d"); g.reset(); g.strokeStyle = c; g.lineWidth = 1.2;
                    [1, 0.5].forEach(k => { g.globalAlpha = 0.28; g.beginPath(); g.ellipse(map.cx - Math.min(width / 2 - 176, 440) * k, map.cy - (height / 2 - 62) * k, Math.min(width / 2 - 176, 440) * 2 * k, (height / 2 - 62) * 2 * k); g.stroke() });
                    p.forEach(q => { g.globalAlpha = q.h.ip === at ? 1 : 0.4; g.lineWidth = q.h.ip === at ? 2.4 : 1.2; g.beginPath(); g.moveTo(map.cx, map.cy); g.lineTo(q.x, q.y); g.stroke() });
                }
            }
            component Cell: Item {
                id: cell
                property string word: ""; property color tint: Look.line; property bool full: false; property bool on: false; property real r: 34
                width: r * 1.74; height: r * 2
                Hex { r: cell.r; color: Look.bg }
                Hex { r: cell.r; color: cell.tint; full: cell.full; opacity: cell.full ? 0.16 : 1 }
                Hex { r: cell.r; color: cell.tint; full: false; line: cell.on ? 4 : 2.2 }
                Word { anchors.centerIn: parent; size: cell.word.length > 2 ? 24 : 32; text: cell.word; color: cell.tint }
            }
            Cell {
                readonly property var h: s.scan.hosts.find(o => o.me) || null
                readonly property bool risky: h !== null && h.ports.some(p => p.risk)
                x: map.cx - width / 2; y: map.cy - height / 2; r: 40; word: "YOU"; tint: risky ? Look.bad : Look.info; full: risky; on: h !== null && h.ip === s.scan.at
                Word { visible: parent.h !== null && s.scan.depth > 0; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + 4; size: 23; color: parent.risky ? Look.bad : Look.ink; text: visible ? parent.h.ports.length + (parent.h.ports.length === 1 ? " open door" : " open doors") : "" }
                MouseArea { anchors.fill: parent; enabled: parent.h !== null; onClicked: { s.scan.choose(parent.h.ip); s.scan.page = "door" } }
            }
            Repeater {
                model: map.places
                Item {
                    id: one
                    required property var modelData
                    readonly property var h: modelData.h
                    readonly property bool lefty: modelData.x < map.cx - 2
                    x: modelData.x; y: modelData.y
                    Cell { x: -width / 2; y: -height / 2; word: !one.h.done && s.scan.works ? "?" : s.scan.depth === 0 ? "" : String(one.h.ports.length); tint: s.hue(one.h); full: one.h.ports.some(p => p.risk); on: one.h.ip === s.scan.at }
                    Word { x: one.lefty ? -46 - width : 46; y: -30; size: 25; width: Math.min(implicitWidth, 160); elide: Text.ElideRight; text: s.scan.name(one.h); color: one.h.new ? Look.bad : Look.ink }
                    Mono { x: one.lefty ? -46 - width : 46; y: 2; size: 17; text: one.h.ip; opacity: 0.85 }
                    MouseArea { x: -40; y: -40; width: 80; height: 80; onClicked: { s.scan.choose(one.h.ip); s.scan.page = "door" } }
                }
            }
            Word { visible: map.many; anchors.right: parent.right; y: 0; size: 23; text: (map.others.length - map.most) + " more devices: press Tab for the list"; color: Look.warn }
        }
        ListView {
            id: list
            anchors.fill: parent; visible: s.rows; clip: true
            model: s.scan.hosts
            currentIndex: s.scan.hosts.findIndex(h => h.ip === s.scan.at); highlightMoveDuration: 0
            delegate: Pick {
                required property var modelData
                width: ListView.view.width
                name: s.scan.name(modelData) + (modelData.new ? "  (new)" : "") ; more: modelData.ip + (modelData.maker ? "   " + modelData.maker : "")
                code: modelData.ports.map(p => p.n).slice(0, 8).join(" ") + (modelData.ports.length > 8 ? " ..." : ""); tail: s.scan.depth === 0 ? "" : modelData.ports.length + (modelData.ports.length === 1 ? " open door" : " open doors")
                on: modelData.ip === s.scan.at; tint: s.tone(modelData) === "bad" ? Look.bad : Look.line
                onClicked: { s.scan.choose(modelData.ip); s.scan.page = "door" }
            }
        }
        facts: Column {
            width: parent.width; spacing: 4
            Item {
                width: parent.width; height: 44
                Mono { base: 30; size: 19; text: s.scan.works ? s.scan.task || "WORKS" : s.scan.state === "done" ? "DONE" : "STOPPED"; width: parent.width - 100; elide: Text.ElideRight }
                Word { x: parent.width - width; base: 32; size: 36; visible: s.scan.works; text: Math.floor(s.scan.part * 100) + "%"; color: Look.num }
            }
            Grid {
                columns: 24; spacing: 2
                Repeater { model: 120; Hex { required property int index; r: 7.2; readonly property bool lit: index < s.scan.part * 120; full: lit; color: Look.line; opacity: lit ? 1 : 0.3 } }
            }
            Item { width: 1; height: 14 }
            Fact { visible: s.scan.steps > 1 && s.scan.works; name: "Step"; value: s.scan.step + " of " + s.scan.steps }
            Fact { visible: s.scan.works && s.scan.left > 0; name: "Left, says nmap"; value: s.clock(s.scan.left) }
            Fact { visible: s.scan.took > 0; name: "It took"; value: s.clock(s.scan.took) }
            Item { width: 1; height: 14 }
            Mono { size: 19; text: "FOUND" }
            Fact { name: "Devices"; value: String(s.scan.hosts.length) }
            Fact { visible: s.scan.depth > 0; name: "Open ports"; value: String(s.scan.doors) }
            Fact { visible: s.scan.before > 0; name: "New since " + s.when(s.scan.before); value: String(s.scan.fresh); tint: s.scan.fresh ? Look.bad : Look.ok }
            Fact { visible: s.scan.lost.length > 0; name: "Gone"; value: s.scan.lost.slice(0, 3).join(", ") + (s.scan.lost.length > 3 ? " ..." : ""); tint: Look.warn }
            Item { width: 1; height: 14 }
            Mono { size: 19; text: s.scan.commands.length > 1 ? "THE COMMANDS" : "THE COMMAND" }
            Repeater { model: s.scan.commands; Mono { required property string modelData; width: parent.width; wrapMode: Text.Wrap; size: 19; text: modelData; color: Look.ink } }
        }
    }

    // ---------- 3: one device ----------
    Board {
        id: three
        visible: s.scan.page === "door"; anchors.fill: parent
        readonly property var h: s.host || ({ ip: "", ports: [], gone: [] })
        title: s.host ? s.scan.name(s.host) : ""; note: h.ip
        keys: [["UP DOWN", "Door"], ["C", "Copy"], ["R", "Look for the programs"], ["ESC", "Back to the map"]]
        onPress: k => s.act(k)
        readonly property real c1: 100
        readonly property real c2: inner.width * 0.32
        Mono { base: 22; size: 19; text: "DOOR" } Mono { x: three.c1; base: 22; size: 19; text: "WHAT IT IS" } Mono { x: three.c2; base: 22; size: 19; text: "PROGRAM, AS IT SAYS" }
        Mono { x: parent.width - width; base: 22; size: 19; text: "SINCE LAST TIME"; visible: s.scan.before > 0 }
        ListView {
            id: doors
            y: 36; width: parent.width; height: parent.height - 46 - tell.height; clip: true
            model: three.h.ports; currentIndex: s.door; highlightMoveDuration: 0
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property color tint: modelData.risk ? Look.bad : Look.line
                width: ListView.view.width; height: 52
                Rectangle { visible: row.index === s.door; width: parent.width; height: 48; color: Qt.alpha(row.tint, 0.13); Rectangle { width: 4; height: parent.height; color: row.tint } }
                Word { x: 16; base: 35; size: 31; text: row.modelData.n; color: row.modelData.risk ? Look.bad : Look.num }
                Word { x: three.c1; base: 34; size: 25; font.weight: Font.Medium; width: three.c2 - x - 10; elide: Text.ElideRight; text: (row.modelData.what || "not known") + (row.modelData.lock ? ", with a lock" : "") + (row.modelData.way !== "tcp" ? " (" + row.modelData.way + ")" : ""); color: Look.ink }
                Mono { x: three.c2; base: 33; size: 20; width: parent.width - x - 90; elide: Text.ElideRight; text: row.modelData.program || (row.modelData.sure ? "" : "named by its number only"); color: Look.ink; opacity: row.modelData.program ? 1 : 0.5 }
                Word { x: parent.width - width - 16; base: 34; size: 25; visible: row.modelData.new === true; text: "new"; color: Look.bad }
                Rule { y: 50; width: parent.width; opacity: 0.35 }
                MouseArea { anchors.fill: parent; onClicked: s.door = row.index }
            }
        }
        Word { visible: !three.h.ports.length; y: 60; size: 27; font.weight: Font.Medium; color: Look.ink; text: s.scan.depth === 0 ? "This scan did not ask for doors. Press R to look for them." : !three.h.done && s.scan.works ? "nmap still looks at this device." : "No open door was found." }
        Rectangle {
            id: tell
            readonly property var r: s.port && s.port.risk || null
            visible: r !== null; y: parent.height - height; width: parent.width; height: r ? 196 : 0; color: Qt.alpha(Look.bad, 0.08)
            Rectangle { width: parent.width; height: 1.6; color: Look.bad }
            Mono { x: 16; base: 32; size: 19; color: Look.bad; text: tell.r ? "PORT " + s.port.n + ", " + tell.r.name + (s.port.sure ? "" : ", IF THE NUMBER TELLS THE TRUTH") : "" }
            Word { x: 16; base: 72; width: parent.width - 32; elide: Text.ElideRight; size: 30; color: Look.ink; text: tell.r ? tell.r.why : "" }
            Word { x: 16; base: 104; width: parent.width - 32; elide: Text.ElideRight; size: 24; font.weight: Font.Medium; text: "Someone in this network may be able to use this." + (s.port && s.port.new ? " This door was not open last time." : "") }
            Mono { x: 16; base: 144; size: 19; text: "WHAT YOU CAN DO" }
            Word { x: 16; base: 178; width: parent.width - 32; elide: Text.ElideRight; size: 25; font.weight: Font.Medium; color: Look.ink; text: tell.r ? tell.r.do : "" }
        }
        facts: Column {
            width: parent.width; spacing: 4
            Mono { size: 19; text: "THIS DEVICE" }
            Fact { name: "Address"; value: three.h.ip }
            Fact { visible: !!three.h.name; name: "Name"; value: three.h.name || "" }
            Fact { visible: !!three.h.maker; name: "Maker of its network card"; value: three.h.maker || "" }
            Fact { visible: !!three.h.mac; name: "Hardware address"; value: three.h.mac || "" }
            Fact { visible: !!three.h.system; name: "System, a guess"; value: three.h.system || "" }
            Fact { visible: three.h.wait > 0; name: "Answers in"; value: Number(three.h.wait || 0).toFixed(1) + " ms" }
            Item { width: 1; height: 14 }
            Mono { size: 19; text: "ITS DOORS"; visible: s.scan.depth > 0 }
            Fact { visible: s.scan.depth > 0; name: "Open"; value: String(three.h.ports.length) }
            Fact { visible: s.scan.depth > 0; name: "Closed"; value: String(three.h.closed || 0) }
            Fact { visible: s.scan.depth > 0; name: "No answer"; value: String(three.h.silent || 0) }
            Fact { visible: (three.h.gone || []).length > 0; name: "Closed since last time"; value: (three.h.gone || []).join(" "); tint: Look.ok }
            Item { width: 1; height: 14 }
            Mono { size: 19; text: "THE COMMAND" }
            Mono { width: parent.width; wrapMode: Text.Wrap; size: 19; text: s.again; color: Look.ink }
        }
    }
}
