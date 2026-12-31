import QtQuick
import qs.kit
// One page at a time. Escape goes back, "/" finds a command, L opens the lessons, W opens the same view in the real Wireshark.
FocusScope {
    id: s
    property var ear
    property var app
    focus: true
    function rest() { hands.forceActiveFocus() }     // no line is open: the letters are keys again
    Item { id: hands }
    function big(n) { return n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : n >= 1e6 ? (n / 1e6).toFixed(1) + " MB" : n >= 1e3 ? Math.round(n / 1e3) + " KB" : n + " B" }
    function clock(n) { return Math.floor(n / 60) + ":" + ("0" + Math.floor(n % 60)).slice(-2) }
    function many(n) { return String(n).replace(/\B(?=(\d{3})+(?!\d))/g, " ") }
    function tone(t) { return t === "bad" ? Look.bad : t === "locked" ? Look.ok : t === "answer" ? Look.num : t === "ask" ? Look.info : Look.ink }
    readonly property string filterNow: ear.page === "list" || ear.page === "text" ? ear.list.filter : ear.page === "who" && ear.who ? (ear.who.indexOf(":") >= 0 ? "ipv6" : "ip") + ".addr == " + ear.who : ear.page === "find" && load.item.chosen ? load.item.chosen.filter : ear.page === "build" ? load.item.filter : ""
    function seen() { return load.item && load.item.state2 ? load.item.state2() : null }
    // Every page may use a key first. What is left means the same everywhere.
    function act(k) {
        if (load.item.act && load.item.act(k)) return;
        if (k === "ESC") { if (!ear.back()) app.open = false }
        else if (k === "L") ear.learn();
        else if (k === "/") { if (ear.sum.packets) ear.find(); else ear.say("Listen first, or press P for the practice record. Then the commands have something to count.") }
        else if (k === "B") ear.build();
        else if (k === "W") ear.shark(filterNow);
        else if (k === "S") ear.send({ do: "save" });
        else if (k === "C" && filterNow) ear.copy(filterNow);
        else if (k === "P") { ear.practice(); ear.go("who") }
    }
    Keys.onPressed: e => {
        e.accepted = true;
        const n = { [Qt.Key_Escape]: "ESC", [Qt.Key_Return]: "ENTER", [Qt.Key_Enter]: "ENTER", [Qt.Key_Tab]: "TAB", [Qt.Key_Up]: "UP", [Qt.Key_Down]: "DOWN", [Qt.Key_Left]: "LEFT", [Qt.Key_Right]: "RIGHT", [Qt.Key_Delete]: "DEL", [Qt.Key_Space]: "SPACE", [Qt.Key_PageDown]: "PGDN", [Qt.Key_PageUp]: "PGUP" }[e.key];
        if (n) { if (!e.isAutoRepeat || ["UP", "DOWN", "PGUP", "PGDN"].indexOf(n) >= 0) act(n) }
        else if (!(e.modifiers & (Qt.ControlModifier | Qt.AltModifier)) && e.text.trim() && !e.isAutoRepeat) act(e.text.toUpperCase());
        else e.accepted = false;
    }
    Loader {
        id: load
        anchors.fill: parent; focus: true
        source: ({ ask: "Ask", who: "Who", list: "Talk", text: "Follow", find: "Find", build: "Build", learn: "Learn" })[s.ear.page] + ".qml"
        onLoaded: { if (item.start) item.start(); else s.rest() }
        Binding { target: load.item; property: "ear"; value: s.ear; when: load.status === Loader.Ready }
        Binding { target: load.item; property: "s"; value: s; when: load.status === Loader.Ready }
    }
}
