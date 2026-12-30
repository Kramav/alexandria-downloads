pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
// Colors. SEELE's own never change. The frame takes the look of NERV when NERV is there.
Singleton {
    id: l
    function table(text) { try { return JSON.parse(text) || {} } catch (e) { return ({}) } }
    component Read: FileView { blockLoading: true; printErrors: false }
    Read { id: own; path: "/etc/seele/settings.json" }
    Read { id: changed; path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/seele/settings.json" }
    Read { id: base; path: "/etc/nerv/defaults.json" }
    Read { id: mine; path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/nerv/settings.json" }
    Read { id: theme; path: l.nerv ? "/etc/nerv/themes/" + l.look + ".json" : "" }
    readonly property var set: Object.assign({ motion: true, logoColor: "screen" }, table(own.text()), table(changed.text()))
    readonly property bool nerv: base.text() !== ""
    readonly property var pick: Object.assign({ look: "orange", script: "japanese", lines: "auto", motion: "on" }, table(base.text()), table(mine.text()))
    readonly property string look: pick.look === "amber" ? "amber" : "orange"
    readonly property var c: Object.assign({ bg: "#000000", line: "#ff7a00", num: "#ffb000", ok: "#39ff6a", ink: "#dcdcd8", dim: "#6b3a10", crt: false }, table(theme.text()))
    // The large words, Japanese or simplified Chinese (nerv-ctl script). Checked in the dictionary CC-CEDICT.
    readonly property bool chinese: pick.script === "chinese"
    readonly property var words: ({ "着信": "来电", "接続": "连接", "通話中": "通话中", "終了": "结束", "定刻": "准时" })
    function tr(word) { return chinese && words[word] || word }
    readonly property bool motion: set.motion && pick.motion !== "off"
    readonly property bool crt: nerv && (pick.lines === "auto" ? c.crt === true : pick.lines === "on")
    readonly property color ground: c.bg
    readonly property color line: c.line
    readonly property color ink: c.ink
    readonly property color num: c.num
    readonly property color ok: c.ok
    readonly property color dim: c.dim

    readonly property color black: "#040305"
    readonly property color red: "#ff2b33"
    readonly property color hot: "#ff5a4d"
    readonly property color lamp: "#efeaff"
    readonly property color violet: "#5a4bd0"
    readonly property string logo: "file:///etc/seele/logo.png"
    readonly property bool tinted: set.logoColor !== "own"
    readonly property string narrow: "Barlow Condensed"
    readonly property string kanji: chinese ? "Noto Serif CJK SC" : "Noto Serif CJK JP"
    readonly property string wide: "Archivo"
    readonly property string mono: "IBM Plex Mono"
}
