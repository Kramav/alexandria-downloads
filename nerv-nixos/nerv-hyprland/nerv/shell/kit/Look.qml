pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Words.js" as Words

// Colors and live choices. Watches the small file that nerv-ctl writes.
Singleton {
    id: root
    readonly property string etc: Quickshell.env("NERV_ETC") || "/etc/nerv"
    readonly property var allowed: ({ look: ["orange", "amber"], frame: ["orange", "halfway", "amber"], clock: ["serif", "cells"], script: ["japanese", "chinese"], lines: ["auto", "on", "off"], motion: ["on", "off"], sound: ["on", "off"], glass: ["on", "off"] })
    readonly property var numbers: ["dim", "behind", "typing"]       // 0 to 100
    property var base: ({ look: "orange", frame: "orange", clock: "serif", script: "japanese", lines: "auto", motion: "on", sound: "off", glass: "on", dim: 50, behind: 85, typing: 50 })
    property var mine: ({})

    function choice(k) { return mine[k] !== undefined ? mine[k] : base[k] }
    readonly property string look: choice("look")
    readonly property string frame: choice("frame")            // color of the frames in the orange look
    readonly property string clock: choice("clock")
    readonly property bool chinese: choice("script") === "chinese"
    function tr(word) { return chinese && Words.CHINESE[word] || word }     // the large characters
    readonly property bool motion: choice("motion") === "on"
    readonly property bool sound: choice("sound") === "on"
    readonly property bool glass: choice("glass") === "on"
    readonly property real behind: choice("behind") / 100     // brightness of the wall behind windows
    readonly property real typing: choice("typing") / 100     // the same while you type

    // Known words only, so a damaged file can never break a screen.
    function clean(text) {
        const out = {};
        try {
            const d = JSON.parse(text);
            for (const k in allowed) if (allowed[k].indexOf(d[k]) >= 0) out[k] = d[k];
            for (const k of numbers) if (Number.isInteger(d[k]) && d[k] >= 0 && d[k] <= 100) out[k] = d[k];
            if (out.typing === undefined && out.behind === 70) delete out.behind;      // 70 was the start value before "typing" came
        } catch (e) { return null }
        return out;
    }
    // Limits and times, for example option("heat.after"). See options.json.
    property var optionRows: []
    readonly property var optionMap: { const o = {}; optionRows.forEach(g => g.rows.forEach(r => o[r.key] = r)); return o }
    property var plain: ({})              // everything in defaults.json, as it stands there
    property var own: ({})                // the same for the file of nerv-ctl
    function fits(r, v) { return r.type === "bool" ? typeof v === "boolean" : r.type === "list" ? Array.isArray(v) : v === null ? r.off === true : Number.isInteger(v) && v >= r.min && v <= r.max }
    function firstOf(k) { const r = optionMap[k]; return r && plain[k] !== undefined && fits(r, plain[k]) ? plain[k] : r ? r.start : undefined }
    function option(k) { const r = optionMap[k]; return r && own[k] !== undefined && fits(r, own[k]) ? own[k] : firstOf(k) }
    FileView { path: root.etc + "/options.json"; blockLoading: true; onLoaded: { const d = root.table(text()); if (Array.isArray(d)) root.optionRows = d } }
    // The logo (nerv.logo). It is fixed when the system is built.
    readonly property string logo: "file://" + etc + "/logo.png"
    property bool logoTinted: true

    function table(text) { try { return JSON.parse(text) } catch (e) { return ({}) } }

    FileView {
        path: root.etc + "/defaults.json"; blockLoading: true
        onLoaded: { root.base = Object.assign({}, root.base, root.clean(text()) || {}); root.plain = root.table(text()); root.logoTinted = root.plain.logoColor !== "own" }
    }
    FileView {
        path: Quickshell.env("NERV_SETTINGS") || (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/nerv/settings.json"
        blockLoading: true; watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { const d = root.clean(text()); if (d) { root.mine = d; root.own = root.table(text()) } }
    }
    FileView { id: fo; path: root.etc + "/themes/orange.json"; blockLoading: true }
    FileView { id: fh; path: root.etc + "/themes/orange-halfway.json"; blockLoading: true }
    FileView { id: fm; path: root.etc + "/themes/orange-amber.json"; blockLoading: true }
    FileView { id: fa; path: root.etc + "/themes/amber.json"; blockLoading: true }
    readonly property var orange: table((frame === "halfway" ? fh : frame === "amber" ? fm : fo).text())
    readonly property var amber: table(fa.text())
    readonly property var c: look === "amber" ? amber : orange

    // Old-screen lines. "auto" follows the look: amber has them, orange does not.
    readonly property bool crt: choice("lines") === "auto" ? c.crt === true : choice("lines") === "on"
    readonly property color bg: c.bg
    readonly property color line: c.line
    readonly property color num: c.num
    readonly property color ok: c.ok              // lines and letters
    readonly property color area: c.area          // large calm areas
    readonly property color warn: c.warn
    readonly property color bad: c.bad
    readonly property color alert: c.alert        // alerts are red in every look
    readonly property color soft: c.soft          // the same for the slim strip
    readonly property color info: c.info
    readonly property color ink: c.ink
    readonly property color name: c.name || c.ok  // names of the MAGI
    readonly property color word: c.word || c.ink // the words in them

    readonly property string serif: chinese ? "Noto Serif CJK SC" : "Noto Serif CJK JP"
    readonly property string narrow: "Barlow Condensed"
}
