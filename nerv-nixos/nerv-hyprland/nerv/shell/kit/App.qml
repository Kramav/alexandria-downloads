import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.kit
// The window of a part such as Launch or the AI window. Closed, it costs nothing. The key opens it, brings it to this workspace, or closes it.
Scope {
    id: app
    property string title: ""
    property real w: 1500
    property real h: 900
    property bool open: false
    property Component view               // what stands in the window; it gets the keys
    property var window: null
    readonly property var top: open ? Hyprland.toplevels.values.find(t => t.title === title) || null : null
    readonly property bool seen: open && (!top || !top.workspace || top.workspace.active)
    function toggle() { if (!open) open = true; else if (seen) open = false; else { open = false; Qt.callLater(() => app.open = true) } }
    function show() { if (!open || !seen) toggle() }
    LazyLoader {
        active: app.open
        FloatingWindow {
            id: win
            title: app.title
            implicitWidth: app.w; implicitHeight: app.h; minimumSize: Qt.size(320, 220)
            color: Look.bg
            onClosed: app.open = false
            Loader {
                id: load
                // Letters are never larger than on the wall, and a small window shows less instead of tiny text.
                readonly property real unit: Math.max(0.5, Math.min(1, win.screen.width / 1920, win.screen.height / 1000))
                width: win.width / unit; height: win.height / unit; scale: unit; transformOrigin: Item.TopLeft
                focus: true; sourceComponent: app.view
                onLoaded: { app.window = item; item.forceActiveFocus() }
                Component.onDestruction: app.window = null
            }
            Crt { anchors.fill: parent; visible: Look.crt }
        }
    }
}
