pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colors and live choices. Watches the small file that nerv-ctl writes.
Singleton {
    id: root
    readonly property string etc: Quickshell.env("NERV_ETC") || "/etc/nerv"
    readonly property var allowed: ({ look: ["orange", "amber"], clock: ["serif", "cells"], lines: ["auto", "on", "off"], motion: ["on", "off"], sound: ["on", "off"] })
    property var base: ({ look: "orange", clock: "serif", lines: "auto", motion: "on", sound: "off" })
    property var mine: ({})

    function choice(k) { return mine[k] !== undefined ? mine[k] : base[k] }
    readonly property string look: choice("look")
    readonly property string clock: choice("clock")
    readonly property bool motion: choice("motion") === "on"
    readonly property bool sound: choice("sound") === "on"

    // Known words only, so a damaged file can never break a screen.
    function clean(text) {
        const out = {};
        try {
            const d = JSON.parse(text);
            for (const k in allowed) if (allowed[k].indexOf(d[k]) >= 0) out[k] = d[k];
        } catch (e) { return null }
        return out;
    }
    function table(text) { try { return JSON.parse(text) } catch (e) { return ({}) } }

    FileView {
        path: root.etc + "/defaults.json"; blockLoading: true
        onLoaded: root.base = Object.assign({}, root.base, root.clean(text()) || {})
    }
    FileView {
        path: Quickshell.env("NERV_SETTINGS") || (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/nerv/settings.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { const d = root.clean(text()); if (d) root.mine = d }
    }
    FileView { id: fo; path: root.etc + "/themes/orange.json"; blockLoading: true }
    FileView { id: fa; path: root.etc + "/themes/amber.json"; blockLoading: true }
    readonly property var orange: table(fo.text())
    readonly property var amber: table(fa.text())
    readonly property var c: look === "amber" ? amber : orange

    // Old-screen lines. "auto" follows the look: amber has them, orange does not.
    readonly property bool crt: choice("lines") === "auto" ? c.crt === true : choice("lines") === "on"
    readonly property color bg: c.bg
    readonly property color line: c.line
    readonly property color num: c.num
    readonly property color ok: c.ok
    readonly property color warn: c.warn
    readonly property color bad: c.bad
    readonly property color info: c.info
    readonly property color ink: c.ink

    readonly property string serif: "Noto Serif CJK JP"
    readonly property string narrow: "Barlow Condensed"
}
