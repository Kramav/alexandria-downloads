import QtQuick
import Quickshell
import Quickshell.Io
import qs.kit
// All limits and times. A change works at once. The page shows the command, the line for nerv.nix and the file that is written.
Panel {
    id: s
    property int group: 0
    property var extra: []                // groups of other modules, such as SEELE: /etc/nerv-add/*.json
    readonly property var groups: Look.optionRows.concat(extra)
    readonly property var g: groups[group] || { group: "", rows: [] }
    readonly property var row: g.rows[pick] || null
    readonly property string tool: g.command || "nerv-ctl"
    property var others: ({})             // values of the other module on this page: what you change here
    FileView { id: theirs; path: s.g.command && s.g.file ? s.g.file.replace("~", Quickshell.env("HOME")) : ""; blockLoading: true; printErrors: false }
    readonly property var saved: { try { return g.command && JSON.parse(theirs.text()) || {} } catch (e) { return ({}) } }
    onGroupChanged: others = {}
    function now(r) { return !g.command ? Look.option(r.key) : others[r.key] !== undefined ? others[r.key] : saved[r.key] !== undefined ? saved[r.key] : r.start }
    function first(r) { return g.command ? r.start : Look.firstOf(r.key) }
    function word(r, v) { return v === null || v === false || Array.isArray(v) && !v.length ? r.type === "bool" ? "NO" : "NEVER" : v === true ? "YES" : r.type === "odds" ? "1 IN " + v : (Array.isArray(v) ? v.join(", ") : v) + (r.unit || "") }
    function plain(v) { return v === null || v === false || Array.isArray(v) && !v.length ? "off" : v === true ? "on" : Array.isArray(v) ? v.join(",") : "" + v }
    function nix(r, v) { return v === null ? "null" : Array.isArray(v) ? "[ " + v.join(" ") + " ]" : "" + v }
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }
    function set(v) {
        const r = row; if (!r || same(v, now(r))) return;
        if (g.command) others = Object.assign({}, others, { [r.key]: v }); else Look.own = Object.assign({}, Look.own, { [r.key]: v });      // show it at once; the file follows
        Quickshell.execDetached([tool, r.key, same(v, first(r)) ? "start" : plain(v)]);
    }
    function turn(way) {
        const r = row, v = now(r); if (!r) return;
        if (r.type === "bool") return set(!v);
        if (r.type === "list") { const c = r.choices, i = c.findIndex(x => same(x, v)); return set(c[(i + way + c.length) % c.length]) }
        if (v === null) return set(way > 0 ? r.min : r.max);
        const next = way > 0 ? Math.floor(v / r.step) * r.step + r.step : Math.ceil(v / r.step) * r.step - r.step;
        if (next < r.min || next > r.max) return set(v > r.min && next < r.min ? r.min : v < r.max && next > r.max ? r.max : r.off ? null : v);
        set(next);
    }
    title: "SETTINGS"; under: g.group; corner: (group + 1) + " OF " + groups.length
    rows: g.rows.map(r => [r.name, word(r, now(r))])
    keys: [["↑ ↓", "choose"], ["← →", "change"], ["TAB", "next group"], ["BACKSPACE", "start value"], ["ESC", "close"]]
    onKey: e => {
        if (e.key === Qt.Key_Right) turn(1); else if (e.key === Qt.Key_Left) turn(-1);
        else if (e.key === Qt.Key_Tab) { pick = 0; group = (group + 1) % groups.length } else if (e.key === Qt.Key_Backtab) { pick = 0; group = (group + groups.length - 1) % groups.length }
        else if (e.key === Qt.Key_Backspace && row) set(first(row));
    }
    Word { x: 20; y: s.below + 20; width: 770; wrapMode: Text.WordWrap; size: 30; font.weight: Font.Medium; color: Look.ink; text: s.row ? s.row.text : "" }
    Item {
        y: s.below + 160; visible: !!s.row
        Repeater {
            model: s.row ? [["NOW", s.tool + " " + s.row.key + " " + s.plain(s.now(s.row)), Look.ok], ["IN NIX", (s.g.nix || "nerv.") + s.row.key + " = " + s.nix(s.row, s.now(s.row)) + ";", Look.ink], ["WRITES", s.g.file || "~/.local/state/nerv/settings.json", Look.ink],
                            ["", s.same(s.now(s.row), s.first(s.row)) ? "" : "START VALUE " + s.word(s.row, s.first(s.row)), Look.num]] : []
            Item { required property int index; required property var modelData; y: index * 42; Mono { x: 20; text: modelData[0]; opacity: 0.85 } Mono { x: 170; text: modelData[1]; color: modelData[2] } }
        }
    }
    Process { running: true; command: ["sh", "-c", "for f in /etc/nerv-add/*.json; do [ -r \"$f\" ] && cat \"$f\" && printf '\\036'; done"]
        stdout: StdioCollector { onStreamFinished: { const all = []; text.split("\x1e").forEach(t => { try { const g = JSON.parse(t); if (g.group && g.rows.length) all.push(g) } catch (e) {} }); s.extra = all } } }
}
