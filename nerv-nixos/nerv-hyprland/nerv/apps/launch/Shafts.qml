import QtQuick
import qs.kit
// Each game stands in its own shaft. Enter opens the four locks, each one after a real check, and the game climbs for as long as Steam needs.
FocusScope {
    id: s
    property var launch
    property var app
    readonly property var g: launch.game
    readonly property bool going: launch.state === "start" || launch.state === "open"
    readonly property bool hot: going && locks >= 4
    readonly property color tint: hot ? Look.alert : Look.num
    focus: true
    Keys.onPressed: e => {
        e.accepted = true;
        if (e.key === Qt.Key_Escape) { if (launch.state === "start" && launch.waited > 0) launch.stop(); app.open = false }
        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) launch.choose(-1);
        else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) launch.choose(1);
        else if (e.isAutoRepeat) return;
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) launch.launch();
        else if (e.key === Qt.Key_S) { launch.openSteam(); app.open = false }
        else e.accepted = false;
    }
    function state() { return { locks: locks, rise: rise, shafts: many, from: from } }

    // ---- places ----
    readonly property bool narrow: width < 1150
    readonly property real side: narrow ? width - 40 : 470          // the facts of the game
    readonly property real px: narrow ? 20 : width - side - 40
    readonly property real step: 184
    readonly property int many: Math.max(1, Math.min(9, Math.floor(((narrow ? width : px - 40) - 160) / step)))
    readonly property int from: Math.max(0, Math.min(launch.at - Math.floor(many / 2), launch.games.length - many))
    readonly property real roof: 96
    readonly property real floor: narrow ? height * 0.52 : height - 76
    readonly property real rest: floor - 270                        // the upper edge of a waiting game

    // ---- the start ----
    property int locks: 0
    property real rise: 0             // 0: on the ground, 1: out of the shaft
    readonly property var checks: {
        const b = Sense.s.battery, h = Sense.s.heat, out = [], limit = Look.option("heat.yellow");
        out.push(["POWER", !b ? "FROM THE WALL" : b.draining ? "BATTERY " + Math.round(b.level) + "%" : "PLUGGED IN", b && b.draining ? Look.warn : Look.ok]);
        out.push(["HEAT", h === null || h === undefined ? "NO READING" : Math.round(h) + " °C", h === null || h === undefined ? Look.line : limit && h >= limit ? Look.warn : Look.ok]);
        out.push(["UPDATES", !g ? "" : !g.ready ? "NOT COMPLETE" : g.waits ? g.update ? big(g.update) + " FIRST" : "STEAM LOADS ONE FIRST" : "NONE WAITING", g && (g.waits || !g.ready) ? Look.warn : Look.ok]);
        out.push(["STEAM", launch.steamSays || (launch.command ? "READY" : "COMMAND IS MISSING"), launch.command ? Look.ok : Look.bad]);
        return out;
    }
    onGoingChanged: {
        if (going) { locks = Look.motion ? 0 : 4; rise = 0; if (Look.motion) open.restart(); else climb.start() }
        else { open.stop(); climb.stop(); out.stop(); locks = 0; rise = 0 }
    }
    Connections { target: s.launch; function onStateChanged() { if (s.launch.state === "open") { climb.stop(); s.locks = 4; if (Look.motion) out.restart() } } }
    Timer { id: open; interval: 600; repeat: true; onTriggered: { s.locks++; if (s.locks >= 4) { stop(); if (s.launch.state === "start") climb.start(); band.restart() } } }
    NumberAnimation { id: climb; target: s; property: "rise"; to: 0.62; duration: 30000; easing.type: Easing.OutQuad }
    NumberAnimation { id: out; target: s; property: "rise"; to: 1.35; duration: 800; easing.type: Easing.InQuad }
    Timer { id: band; interval: 2600 }
    property int flicker: 0
    Timer { interval: 70; repeat: true; running: s.rise > 0 && Look.motion && s.app.seen; onTriggered: s.flicker = (s.flicker + 1) % 1000 }

    function big(n) { return n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : n >= 1e6 ? Math.round(n / 1e6) + " MB" : n ? Math.ceil(n / 1e3) + " KB" : "0" }
    function day(n) { return n ? Qt.formatDate(new Date(n * 1000), "d MMM yyyy").toUpperCase() : "NEVER" }

    // ---- the walls of the shafts: drawn once ----
    Canvas {
        id: walls
        visible: s.launch.games.length > 0
        y: 0; width: s.narrow ? s.width : s.px - 40; height: s.floor + 2
        property color c: Look.line
        property int n: Math.max(0, Math.min(s.many, s.launch.games.length))
        onCChanged: requestPaint(); onNChanged: requestPaint(); onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"), top = s.roof, low = s.floor;
            g.reset(); g.strokeStyle = c;
            const lines = (o, w, f) => { g.globalAlpha = o; g.lineWidth = w; g.beginPath(); f(); g.stroke() };
            lines(0.55, 1.2, () => { for (let y = top + 8, i = 0; y < low; y += 17, i++) { g.moveTo(28, y); g.lineTo(i % 6 ? 40 : 58, y) } g.moveTo(28, top); g.lineTo(28, low) });
            lines(0.9, 2.2, () => { g.moveTo(28, top); g.lineTo(width, top) });
            lines(0.55, 1.2, () => { for (let x = 28; x < width; x += 15) { g.moveTo(x, top); g.lineTo(x - 8, top - 14) } });
            for (let i = 0; i < n; i++) {
                const x = 158 + i * s.step;
                lines(0.75, 1.2, () => { for (const d of [0, 100]) { g.moveTo(x + d, top); g.lineTo(x + d, low) } });
                lines(0.4, 1.2, () => { for (const d of [8, 92]) { g.moveTo(x + d, top); g.lineTo(x + d, low) } });
                lines(0.4, 1, () => { for (let y = top + 12, k = 0; y < low; y += 12, k++) { g.moveTo(x + 8, y); g.lineTo(x + (k % 5 ? 15 : 24), y); g.moveTo(x + 92, y); g.lineTo(x + (k % 5 ? 85 : 76), y) } });
            }
        }
    }
    // ---- the games ----
    Repeater {
        model: s.launch.games.slice(s.from, s.from + s.many)
        Item {
            id: shaft
            required property int index
            required property var modelData
            readonly property int n: s.from + index
            readonly property bool on: n === s.launch.at
            readonly property color c: on ? s.tint : modelData.ready ? Look.line : Look.soft
            x: 158 + index * s.step; opacity: on ? 1 : s.going ? 0.45 : 0.75
            Behavior on opacity { enabled: Look.motion; NumberAnimation { duration: 250 } }
            Repeater { model: shaft.on ? [0, 98] : []; Rectangle { required property int modelData; x: modelData; y: s.roof; width: 2; height: s.floor - s.roof; color: shaft.c } }
            Item {
                clip: true; x: 10; y: s.roof + 2; width: 80; height: s.floor - s.roof
                Item {      // the game itself
                    id: car
                    x: 6; width: 68; height: 210; y: s.rest - s.roof - (shaft.on ? s.rise * (s.rest - s.roof + 260) : 0)
                    Rectangle { anchors.fill: parent; color: shaft.on && shaft.modelData.ready ? shaft.c : "transparent"; border { width: 1.4; color: shaft.c } }
                    Repeater { model: 16; Rectangle { required property int index; x: 6; y: 12 + index * 12; width: 56; height: 1.4; color: shaft.on && shaft.modelData.ready ? Look.bg : shaft.c; opacity: shaft.on ? 0.75 : 0.4 } }
                    Rectangle { x: 2; y: 78; width: 64; height: 50; color: Look.bg }
                    Title { mid: 34; base: 114; size: 32; text: String(shaft.n + 1); color: shaft.c }
                    Repeater {      // the fire below it
                        model: shaft.on && s.rise > 0 ? 9 : 0
                        Rectangle {
                            required property int index
                            readonly property real f: Look.motion ? 0.5 + 0.5 * Math.sin(s.flicker * 2.3 + index * 2.4) : 0.6
                            x: 2 + index * 7; y: 212; width: 3 + 3 * f; height: 240 + 260 * f; opacity: 0.85
                            gradient: Gradient { GradientStop { position: 0; color: Look.ink } GradientStop { position: 0.25; color: Look.alert } GradientStop { position: 1; color: "transparent" } }
                        }
                    }
                }
            }
            Repeater {      // the four locks
                model: 4
                Rectangle {
                    required property int index
                    readonly property bool opened: shaft.on && s.going && s.locks > Math.floor(index / 2) * 2 + index % 2
                    x: index % 2 ? 86 + (opened ? 16 : 0) : -4 - (opened ? 16 : 0); y: s.rest + 26 + Math.floor(index / 2) * 150; width: 18; height: 10; color: opened ? Look.ok : shaft.c
                    Behavior on x { enabled: Look.motion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                }
            }
            Word { x: -58; y: s.floor - 34; rotation: -90; transformOrigin: Item.TopLeft; width: s.floor - s.roof - 70; elide: Text.ElideRight; size: shaft.on ? 44 : 32; font.letterSpacing: shaft.on ? 4 : 2.5; text: shaft.modelData.name.toUpperCase(); color: shaft.c }
            MouseArea { x: -60; y: s.roof; width: 170; height: s.floor - s.roof; onClicked: { if (shaft.on) s.launch.launch(); else s.launch.choose(shaft.n - s.launch.at) } }
        }
    }
    // ---- the facts ----
    Item {
        x: s.px; y: s.narrow ? s.floor + 6 : 0; width: s.side; visible: s.g !== null
        Mono { base: 74; size: 20; text: s.launch.games.length === 1 ? "1 GAME" : (s.launch.at + 1) + " OF " + s.launch.games.length + " GAMES"; visible: !s.narrow }
        Mono { x: parent.width - width; base: 74; size: 20; text: "STEAM"; visible: !s.narrow }
        Rule { y: 96; width: parent.width; visible: !s.narrow }
        Word { id: code; base: s.narrow ? 70 : 206; width: parent.width; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 40; size: s.narrow ? 80 : 124; text: s.g ? s.g.id : ""; color: s.tint }
        Column {
            y: s.narrow ? 90 : 236; width: parent.width; spacing: 4
            Repeater {
                model: s.g ? [["FILE", s.g.name.toUpperCase()], ["SIZE", s.big(s.g.size)], ["LAST PLAYED", s.day(s.g.last)]].concat(s.g.proton ? [["RUNS WITH", "PROTON"]] : []) : []
                Item { required property var modelData; width: parent.width; height: 32; Mono { base: 24; size: 19; text: parent.modelData[0]; opacity: 0.8 } Word { x: 180; base: 25; width: parent.width - 180; elide: Text.ElideRight; size: 27; text: parent.modelData[1]; color: s.tint } }
            }
        }
        Repeater {
            model: s.narrow ? [] : s.checks
            Item {
                id: row
                required property int index
                required property var modelData
                readonly property bool done: !s.going || index < s.locks
                y: 430 + index * 58; width: s.side
                Rectangle { x: -20; y: 0; width: 5; height: 28; color: row.modelData[2]; visible: row.done }
                Word { base: 24; size: 25; font.letterSpacing: 3; text: row.modelData[0]; color: row.done ? Look.ink : Look.line }
                Word { x: parent.width - width; base: 24; size: 27; text: row.done ? row.modelData[1] : "· · ·"; color: row.done ? row.modelData[2] : Look.line }
                Rule { y: 40; width: parent.width; opacity: 0.45 }
            }
        }
        Item {      // what happens, or what you can do
            y: s.narrow ? 240 : 720; width: parent.width
            Title { base: 66; size: 84; text: Look.tr("発進"); color: s.launch.state === "no" ? Look.line : s.g && s.g.ready ? s.tint : Look.line; opacity: s.hot && !s.launch.note && Look.motion && s.flicker % 14 > 9 ? 0.35 : 1 }
            Column {
                x: 200; y: 2; width: parent.width - 200
                Mono { size: 19; text: s.launch.state === "start" ? s.launch.waited + " S" : s.launch.state === "open" ? "" : s.g && s.g.ready ? "ENTER" : "" }
                Word {
                    width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                    size: s.launch.state === "idle" && s.g && s.g.ready ? 44 : 28
                    color: s.launch.state === "no" ? Look.warn : s.tint
                    text: s.launch.state === "no" ? s.launch.note : s.launch.state === "open" ? s.launch.note || "THE GAME HAS THE SCREEN"
                        : s.launch.state === "start" ? s.launch.waited > 45 ? "NO WINDOW YET. STEAM MAY ASK YOU SOMETHING: PRESS S." : s.launch.steamSays === "STARTS NOW" ? "STEAM STARTS FIRST" : "STEAM STARTS THE GAME"
                        : !s.g ? "" : s.g.damaged ? "STEAM CANNOT READ THIS GAME. PRESS S AND CHECK ITS FILES THERE." : !s.g.ready ? s.g.part !== null ? Math.round(s.g.part * 100) + "% LOADED. IT IS NOT COMPLETE." : "ITS FILES ARE NOT COMPLETE." : "LAUNCH"
                }
            }
        }
    }
    // ---- nothing to start ----
    Item {
        visible: s.launch.known && !s.launch.games.length; anchors.fill: parent
        Title { mid: parent.width / 2; base: parent.height / 2 - 20; size: 150; text: Look.tr("待機"); color: Look.line }
        Word { mid: parent.width / 2; base: parent.height / 2 + 60; size: 38; text: s.launch.steam ? "NO GAME IS INSTALLED" : "STEAM IS NOT ON THIS COMPUTER"; color: Look.ink }
        Mono { mid: parent.width / 2; base: parent.height / 2 + 110; text: s.launch.steam ? "PRESS S TO OPEN STEAM" : "programs.steam.enable = true;" }
    }
    // ---- the moment of the launch: a red band, for two and a half seconds ----
    Item {
        id: b
        visible: band.running; width: parent.width; height: 300; y: (parent.height - height) / 2; clip: true
        Rectangle { anchors.fill: parent; color: Look.bg; opacity: 0.94 }
        Rule { width: parent.width; height: 3; color: Look.alert } Rule { y: 297; width: parent.width; height: 3; color: Look.alert }
        Title { mid: parent.width / 2; base: 240; size: Math.min(250, parent.width / 4); font.letterSpacing: 70; text: Look.tr("発進"); color: Look.alert }
        Repeater {
            model: b.visible ? 2 : 0
            Row {
                id: strip
                required property int index
                y: index ? 262 : 10; spacing: 70
                x: -140
                NumberAnimation on x { from: strip.index ? 0 : -140; to: strip.index ? -140 : 0; duration: 2300; loops: Animation.Infinite; running: b.visible && Look.motion }
                Repeater { model: Math.ceil(b.width / 140) + 2; Word { width: 70; size: 19; font.letterSpacing: 6; text: "LAUNCH"; color: Look.alert } }
            }
        }
    }
    Row {
        x: 28; y: s.height - 54; spacing: 40; visible: s.launch.games.length > 0
        Key { cap: 118; press: "ENTER"; word: "Launch"; off: !s.g || !s.g.ready || s.going; onClicked: s.launch.launch() }
        Key { cap: 0; press: "← →"; word: "Choose"; off: s.going || s.launch.games.length < 2; onClicked: s.launch.choose(1) }
        Key { cap: 0; press: "S"; word: "Open Steam"; off: !s.launch.command; onClicked: { s.launch.openSteam(); s.app.open = false } }
        Key { cap: 0; press: "ESC"; word: "Close"; visible: s.width > 900; onClicked: s.app.open = false }
    }
}
