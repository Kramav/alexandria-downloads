import QtQuick
import qs.kit
// On the wall, at the right edge below the network, while music plays. The bar has the scale of the other bars there.
Item {
    id: t
    property var deck
    property var wall: null              // set by the wall
    readonly property bool on: wall !== null && deck.plays && Look.option("tape.wall") === true
    readonly property real still: wall ? wall.still : 0
    visible: opacity > 0
    opacity: on ? 1 : 0
    Behavior on opacity { enabled: Look.motion; NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
    x: wall ? wall.wide : 0; y: wall ? wall.head + (wall.tall ? 400 : 336) : 0
    // The words stay for the moment in which it leaves.
    property string song: ""
    property string artist: ""
    function keep() { if (deck.plays) { song = deck.song; artist = deck.artist } }
    Component.onCompleted: keep()
    Connections { target: t.deck; function onSongChanged() { t.keep() } function onArtistChanged() { t.keep() } function onPlaysChanged() { t.keep() } }
    Word { x: -24 - width; base: 0; size: 36; width: Math.min(implicitWidth, 356); elide: Text.ElideRight; text: t.song.toUpperCase(); color: Look.ink; opacity: t.still }
    Mono { x: -24 - width; base: 32; width: Math.min(implicitWidth, 356); elide: Text.ElideRight; text: t.artist.toUpperCase(); opacity: 0.85 * t.still }
    Mono { x: -24 - width; base: 64; text: t.deck.time(t.deck.at) + (t.deck.length ? " OF " + t.deck.time(t.deck.length) : ""); color: Look.num; opacity: t.still }
    Rectangle { visible: t.deck.length > 0; x: -276; y: 80; width: 276; height: 1.2; color: Look.line; opacity: 0.55 }
    Rectangle { visible: t.deck.length > 0; x: -width; y: 80; width: Math.max(3, 276 * t.deck.part); height: 14; color: Look.line; opacity: 0.7 }
}
