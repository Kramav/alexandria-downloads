import QtQuick
import Quickshell.Services.Pipewire
import qs.kit
// The window. Two reels show how much of the song is left, and they turn as in a real recorder: a small reel turns faster.
// Behind the head, the tape carries the sound that left the computer in the last two seconds: left channel above it, right channel below.
FocusScope {
    id: d
    property var music
    property real limit: 1                // letters are never larger than on the wall
    readonly property real unit: Math.max(0.01, Math.min(width / 1240, height / 860, limit))
    readonly property real wide: width / unit
    readonly property real high: height / unit
    readonly property bool plays: music.plays
    readonly property bool empty: music.player === null
    readonly property color tint: plays ? Look.ok : Look.num
    focus: true
    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: e => {
        e.accepted = true;
        if (e.key === Qt.Key_Escape) music.open = false;
        else if (e.key === Qt.Key_Up) music.choose(-1);
        else if (e.key === Qt.Key_Down) music.choose(1);
        else if (e.isAutoRepeat) return;
        else if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) music.press("play");
        else if (e.key === Qt.Key_Right) music.press("next");
        else if (e.key === Qt.Key_Left) music.press("previous");
        else e.accepted = false;
    }
    function state() { return { level: levels.map(v => Math.round(loud(v))), silence: silence, listens: meter.enabled, turn: turnL, shown: shown, trail: trail.filter(t => t[0] > 0 || t[1] > 0).length, width: width, height: height } }

    // ---- the sound that leaves the computer ----
    readonly property bool listening: music.seen && plays
    property var levels: [0, 0]           // 0 to 1, as the sound card gets it
    property real quietFor: 0
    readonly property bool silence: plays && quietFor > 1
    onListeningChanged: { quietFor = 0; levels = [0, 0]; if (!listening) trail = [] }
    PwObjectTracker { objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }
    PwNodePeakMonitor { id: meter; node: Pipewire.defaultAudioSink; enabled: d.listening && Pipewire.defaultAudioSink !== null }
    function loud(v) { return v > 0.001 ? 20 * Math.log(v) / Math.LN10 : -60 }       // decibels. 0 is the loudest that a sound card can play
    function height01(v) { return Math.max(0, Math.min(1, (loud(v) + 48) / 48)) }
    property var trail: []
    function hear() {
        // PipeWire gives the cube root of the loudness, as its volume scale does.
        const p = meter.peaks || [], a = Math.pow(p[0] || 0, 3), b = p.length > 1 ? Math.pow(p[1], 3) : a;
        // A meter rises at once and falls slowly, 1.5 decibels each time.
        levels = [Math.max(a, levels[0] * 0.84), Math.max(b, levels[1] * 0.84)];
        quietFor = a < 0.001 && b < 0.001 ? quietFor + 0.05 : 0;
        if (Look.motion) trail = [[height01(a), height01(b)]].concat(trail).slice(0, 60);
    }

    // ---- motion ----
    // Tape speed 2.4 centimeters in a second, as in a small recorder; a full reel is 25 millimeters large.
    readonly property real pace: 24 / 25 * big
    property real speed: Look.motion && plays ? 1 : 0
    Behavior on speed { enabled: Look.motion; NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    property real shown: 0                // the part of the song on the right reel
    property real turnL: 0
    property real turnR: 0
    readonly property real aim: music.part
    property bool winding: false
    // The next song: the tape winds back to its start.
    onAimChanged: { if (Look.motion && Math.abs(aim - shown) > 0.03 && music.seen) { winding = true; wind.to = aim; wind.restart() } else if (!wind.running) shown = aim }
    NumberAnimation { id: wind; target: d; property: "shown"; duration: 1500; easing.type: Easing.InOutCubic; onStopped: { d.winding = false; d.shown = d.aim } }
    property real wasShown: 0
    // One clock for everything that moves: 20 pictures in a second. The tape moves by one mark in each of them.
    Timer {
        interval: 50; repeat: true; running: d.listening || Look.motion && d.music.seen && (d.speed > 0 || d.winding)
        property double was: 0
        onRunningChanged: was = Date.now()
        onTriggered: {
            if (d.listening) d.hear();
            if (!Look.motion) return;
            const now = Date.now(), s = Math.min(0.2, (now - was) / 1000), wound = d.winding ? (d.shown - d.wasShown) * 14 * d.big : 0, way = d.pace * d.speed * s + wound;
            was = now; d.wasShown = d.shown;
            d.turnL = (d.turnL - way / d.packL * 57.3) % 360; d.turnR = (d.turnR - way / d.packR * 57.3) % 360;
        }
    }

    // ---- places ----
    readonly property real roof: 136
    readonly property real low: high - 218
    readonly property real cx: wide / 2
    readonly property real big: Math.max(60, Math.min((low - roof - 172) / 2, (wide / 2 - 216) / 1.73, 300))     // a full reel
    readonly property real hub: big * 0.3
    readonly property real gap: 176 + 0.73 * big                                                                // from the middle to a hub
    readonly property real cy: roof + (low - roof - (2 * big + 128)) / 2 + big + 8
    readonly property real ty: cy + big + 44                                                                    // the line of the tape
    function radius(part) { return Math.sqrt(hub * hub + (big * big - hub * hub) * part) }
    readonly property bool known: music.length > 0
    readonly property real packL: known ? radius(1 - shown) : hub
    readonly property real packR: known ? radius(shown) : hub

    component Line: Rectangle {
        property real x1; property real y1; property real x2; property real y2
        x: x1; y: y1 - height / 2; width: Math.hypot(x2 - x1, y2 - y1); height: 1.6; color: Look.num; antialiasing: true
        transformOrigin: Item.Left; rotation: Math.atan2(y2 - y1, x2 - x1) * 180 / Math.PI
    }
    // Where a line from the point (px, py) touches a circle. side: 1 or -1.
    function touch(x, y, r, px, py, side) { const a = Math.atan2(py - y, px - x) + side * Math.acos(Math.min(1, r / Math.hypot(px - x, py - y))); return [x + r * Math.cos(a), y + r * Math.sin(a)] }
    readonly property var tl: touch(cx - gap, cy, packL, cx - gap - big * 0.86, ty, 1)
    readonly property var tr: touch(cx + gap, cy, packR, cx + gap + big * 0.86, ty, -1)

    Item {
        width: d.wide; height: d.high; scale: d.unit; transformOrigin: Item.TopLeft
        // ---- what plays ----
        Title { x: 20; base: 100; size: 104; text: Look.tr(d.empty ? "沈黙" : d.plays ? "再生" : "停止"); color: d.tint }
        Word { x: 300; base: 66; size: 64; width: d.wide - 324; elide: Text.ElideRight; font.weight: Font.Medium; text: d.empty ? "NO MUSIC" : d.music.song.toUpperCase(); color: Look.ink }
        Mono { x: 300; base: 106; width: source.x - 330; elide: Text.ElideRight; text: d.empty ? "START A SONG IN ANY PLAYER, OR IN FIREFOX." : [d.music.artist, d.music.player?.trackAlbum].filter(Boolean).join("   ").toUpperCase() }
        Mono { id: source; x: d.wide - 24 - width; base: 106; text: (d.music.player?.identity || "").toUpperCase(); color: Look.num }
        Rule { y: d.roof; width: d.wide }

        // ---- the tape ----
        Reel { x: d.cx - d.gap; y: d.cy; hub: d.hub; pack: d.packL; turn: d.turnL; hollow: !d.known; tint: d.empty ? Look.line : Look.num }
        Reel { x: d.cx + d.gap; y: d.cy; hub: d.hub; pack: d.packR; turn: d.turnR; hollow: !d.known; tint: d.empty ? Look.line : Look.num }
        Item {
            visible: !d.empty
            Line { x1: d.tl[0]; y1: d.tl[1]; x2: d.cx - d.gap - d.big * 0.86; y2: d.ty }
            Line { x1: d.tr[0]; y1: d.tr[1]; x2: d.cx + d.gap + d.big * 0.86; y2: d.ty }
            Line { x1: d.cx - d.gap - d.big * 0.86; y1: d.ty; x2: d.cx + d.gap + d.big * 0.86; y2: d.ty }
            Item {      // the sound on the tape
                id: heard
                x: d.cx; y: d.ty - 24; width: d.gap + d.big * 0.86; height: 48; clip: true
                readonly property real step: d.pace * 0.05
                Repeater {
                    model: Math.min(60, Math.ceil(heard.width / Math.max(4, heard.step)))
                    Rectangle {
                        required property int index
                        readonly property var v: d.trail[index] || [0, 0]
                        x: index * heard.step; width: Math.max(2, heard.step * 0.5)
                        y: 24 - v[0] * 22; height: (v[0] + v[1]) * 22
                        color: Math.max(v[0], v[1]) > 0.875 ? Look.warn : Look.ok; opacity: 0.85
                    }
                }
            }
            Rectangle { x: d.cx - 13; y: d.ty - 30; width: 26; height: 60; color: Look.bg; border { width: 1.6; color: Look.line } Rectangle { x: 12; y: 8; width: 2; height: 44; color: Look.line } }
            Repeater { model: [-1, 1]; Rectangle { required property int modelData; x: d.cx + modelData * (d.gap + d.big * 0.86) - 8; y: d.ty - 8; width: 16; height: 16; radius: 8; color: Look.bg; border { width: 1.6; color: Look.num } } }
        }
        Title { x: d.cx - width / 2; base: d.cy + 26; size: 92; text: d.music.time(d.music.at); color: d.empty ? Look.line : Look.num; visible: !d.empty }
        Mono { x: d.cx - width / 2; base: d.cy + 66; visible: !d.empty; text: d.known ? "OF " + d.music.time(d.music.length) : "NO END KNOWN" }

        // ---- levels: out of the left edge, as on the wall ----
        Rule { y: d.low; width: d.wide; opacity: 0.55 }
        Rectangle { x: 276; y: d.low + 24; width: 1.2; height: 68; color: Look.line; opacity: 0.55 }
        Repeater {
            model: ["LEFT", "RIGHT"]
            Item {
                id: row
                required property int index
                required property string modelData
                readonly property real v: d.levels[index]
                readonly property bool heavy: d.loud(v) > -6
                y: d.low + 24 + index * 34
                Rectangle { y: 6; height: 18; width: 276 * d.height01(row.v); color: row.heavy ? Look.warn : Look.ok; opacity: 0.85 }
                Rectangle { x: 276 * 0.875 - 1; y: 2; width: 2; height: 26; color: Look.warn }
                Mono { x: 300; base: 23; text: row.modelData; color: Look.ink; opacity: 0.85 }
                Mono { x: 420; base: 23; text: !d.plays ? "--" : d.silence ? "SILENCE" : d.loud(row.v) <= -60 ? "--" : Math.round(d.loud(row.v)) + " DB"; color: row.heavy ? Look.warn : d.silence ? Look.line : Look.num }
            }
        }
        // ---- the players ----
        Repeater {
            readonly property int at: d.music.players.indexOf(d.music.player)
            readonly property int from: Math.max(0, Math.min(at - 1, d.music.players.length - 3))
            model: d.music.players.slice(from, from + 3)
            Item {
                id: p
                required property int index
                required property var modelData
                readonly property bool on: modelData === d.music.player
                x: Math.max(620, d.wide - 700); y: d.low + 20 + index * 40; width: d.wide - x; height: 36
                Rectangle { anchors.fill: parent; color: Look.line; visible: p.on }
                Mono { x: 20; base: 26; width: parent.width - 210; elide: Text.ElideRight; text: p.modelData.identity.toUpperCase(); color: p.on ? Look.bg : Look.ink; font.weight: p.on ? Font.DemiBold : Font.Normal }
                Mono { x: parent.width - 24 - width; base: 26; text: p.modelData.isPlaying ? "PLAYS" : "STOPPED"; color: p.on ? Look.bg : p.modelData.isPlaying ? Look.ok : Look.line }
                MouseArea { anchors.fill: parent; onClicked: d.music.want = p.modelData.dbusName }
            }
        }
        Row {
            x: 20; y: d.high - 54; spacing: 44
            Key { cap: 0; press: "←"; word: "Back"; off: !d.music.canBack; onClicked: d.music.press("previous") }
            Key { cap: 118; press: "SPACE"; word: d.plays ? "Stop" : "Play"; off: !d.music.canPlay; onClicked: d.music.press("play") }
            Key { cap: 0; press: "→"; word: "Next"; off: !d.music.canNext; onClicked: d.music.press("next") }
            Key { cap: 0; press: "↑ ↓"; word: "Other player"; off: d.music.players.length < 2; onClicked: d.music.choose(1) }
            Key { cap: 0; press: "ESC"; word: "Close"; onClicked: d.music.open = false }
        }
    }
    Crt { anchors.fill: parent; visible: Look.crt }
}
