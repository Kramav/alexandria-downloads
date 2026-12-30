import QtQuick
import QtQuick.Shapes
import qs.kit
// The call: each person is a stone with the own picture on top. Discord tells who speaks, but not how loud, so the light is only on or off.
Item {
    id: c
    property var talk
    property var app
    readonly property var stone: Look.c.stone     // colors of a stone: top, middle, foot, foot with light, edge, edge with light, glow
    readonly property int most: Math.max(2, Math.min(9, Math.floor((width - 40) / 150)))
    readonly property var shown: {      // who speaks is always shown
        const all = talk.people; if (all.length <= most) return all;
        const first = all.slice(0, most), late = all.slice(most).filter(p => talk.speaks[p.who]);
        return late.length ? first.slice(0, most - 1).concat([late[0]]) : first;
    }
    readonly property real step: Math.min(206, (width - 60) / Math.max(1, shown.length))
    readonly property real k: Math.min(1, step / 206 * 1.06, (height - 170) / 600)       // size of a stone
    readonly property real foot: Math.min(height - 170, (height - 110) / 2 + 300 * k)
    property string time: ""
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: c.app.seen && c.talk.began > 0; onTriggered: { const s = Math.floor((Date.now() - c.talk.began) / 1000); c.time = Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") } }

    Repeater {
        model: c.shown.length
        Item {
            id: st
            required property int index
            readonly property var who: c.shown[index] || ({ who: "", name: "" })
            readonly property bool on: c.talk.speaks[who.who] === true
            readonly property real off: index - (c.shown.length - 1) / 2       // places from the middle
            readonly property real lean: off * 9
            readonly property real half: 84 + Math.abs(off) * 3
            readonly property real tall: 510 + Math.abs(off) * 20
            property real lit: on ? 1 : 0
            Behavior on lit { enabled: Look.motion; NumberAnimation { duration: st.on ? 150 : 500 } }
            x: c.width / 2 + off * c.step; y: c.foot; scale: c.k; transformOrigin: Item.TopLeft
            Shape {      // the light on the ground
                x: st.lean; transform: Scale { yScale: 0.24 }
                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: RadialGradient { centerX: 0; centerY: 0; focalX: 0; focalY: 0; centerRadius: 190; GradientStop { position: 0; color: Qt.alpha(c.stone[6], 0.16 + 0.5 * st.lit) } GradientStop { position: 1; color: "transparent" } }
                    PathAngleArc { centerX: 0; centerY: 0; radiusX: 190; radiusY: 190; startAngle: 0; sweepAngle: 360 }
                }
            }
            Shape {      // the stone
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: LinearGradient { x1: 0; y1: -st.tall; x2: 0; y2: 0; GradientStop { position: 0; color: c.stone[0] } GradientStop { position: 0.55; color: c.stone[1] } GradientStop { position: 1; color: Qt.tint(c.stone[2], Qt.alpha(c.stone[3], st.lit)) } }
                    PathPolyline { path: [Qt.point(-st.half, -st.tall - st.off * 7), Qt.point(st.half, -st.tall + st.off * 7), Qt.point(st.half + st.lean, 0), Qt.point(-st.half + st.lean, 0), Qt.point(-st.half, -st.tall - st.off * 7)] }
                }
                ShapePath { strokeColor: st.lit > 0.1 ? c.stone[5] : c.stone[4]; strokeWidth: 2 + 3 * st.lit; fillColor: "transparent"; startX: -st.half + st.lean; startY: 0; PathLine { x: st.half + st.lean; y: 0 } }
            }
            Item {
                y: -st.tall + 30; opacity: 0.68 + 0.32 * st.lit
                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0, 0, 0, st.off * 0.055, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                Image { id: face; x: -46; width: 92; height: 92; source: c.talk.faces[st.who.who] || ""; visible: status === Image.Ready; asynchronous: true }
                Rectangle { x: -46; width: 92; height: 92; color: "transparent"; visible: !face.visible; border { width: 1.4; color: c.stone[4] } Word { anchors.centerIn: parent; size: 50; text: st.who.name.slice(0, 1).toUpperCase(); color: c.stone[4] } }
                Rectangle { x: -51; y: -5; width: 102; height: 102; color: "transparent"; border { width: 3; color: Look.alert } opacity: st.lit }
                Word { x: -78; width: 156; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; base: 142; size: 32; text: st.who.name.toUpperCase(); color: Look.alert }
                Word { mid: 0; base: 172; size: 19; font.letterSpacing: 1.5; text: st.who.deaf ? "HEARS NOTHING" : st.who.mute ? "MUTED" : "SOUND ONLY"; color: st.who.deaf || st.who.mute ? Look.warn : Look.alert }
            }
        }
    }
    Word { visible: c.talk.people.length > c.shown.length; x: c.width - width - 28; base: 46; size: 25; text: "AND " + (c.talk.people.length - c.shown.length) + " MORE"; color: Look.line }
    Word { visible: c.talk.call !== "" && c.talk.speaker !== ""; mid: c.width / 2; base: c.foot + 78; size: 32; font.weight: Font.Medium; text: c.talk.speaker; color: Look.ink }
    Title { visible: c.talk.call !== "" && c.talk.speaker === ""; mid: c.width / 2; base: c.foot + 78; size: 30; text: Look.tr("沈黙"); color: Look.ink }
    Title { visible: c.talk.call === ""; mid: c.width / 2; base: c.height / 2 - 30; size: 150; text: Look.tr("通話"); color: Look.line }
    Word { visible: c.talk.call === ""; mid: c.width / 2; base: c.height / 2 + 40; size: 36; text: "NO CALL"; color: Look.ink }
    Word { visible: c.talk.call === ""; mid: c.width / 2; base: c.height / 2 + 84; size: 26; font.weight: Font.Medium; text: "Join one in Discord. It appears here."; color: Look.line }

    Word { x: 28; base: c.height - 34; width: Math.max(0, keys.x - 50); elide: Text.ElideRight; size: 25; text: c.talk.call === "" ? "" : c.talk.call + (c.talk.began ? "   " + c.time : ""); color: Look.num }
    Row {
        id: keys
        x: c.width - width - 26; y: c.height - 58; spacing: 24
        Key { cap: 0; press: "M"; word: c.talk.mute ? "You are muted" : "Mute"; onClicked: c.talk.press("mute") }
        Key { cap: 0; press: "D"; word: c.talk.deaf ? "You hear nothing" : "Deafen"; visible: c.width > 480; onClicked: c.talk.press("deaf") }
        Key { cap: 0; press: "T"; word: "Text"; off: !c.talk.reads; visible: c.width > 620; onClicked: c.talk.part = "text" }
        Key { cap: 0; press: "ESC"; word: "Hide"; visible: c.width > 760; onClicked: c.app.open = false }
    }
}
