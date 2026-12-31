import QtQuick
import qs.kit
// The first page: what do you want to know?
Board {
    id: b
    property var ear: null
    property var s: null
    property int at: 0
    property bool file: false
    readonly property var asks: [["Who does this computer talk to?", "Each partner, by name, with the program that talks.", "tcp || udp || icmp", ""], ["What goes out without a lock?", "Text that others on the way can read.", "http || ftp || telnet", "http || ftp || telnet || ipp || smtp || pop || imap"], ["Why is it slow?", "Lost packets, long waits, and on which side.", "tcp.analysis.flags", "tcp.analysis.flags || dns.time > 0.1"], ["Which names are looked up?", "Each question to the address book of the internet (DNS).", "dns", "dns || mdns"], ["Your own filter", "From blocks, or the line that you would type in Wireshark.", "...", ""]]
    title: "Listen"; note: ear ? ear.live ? "listens on " + ear.place : ear.place : ""
    advice: !ear ? "" : ear.note || (!ear.tools ? "Wireshark is not installed." : "Listen only in a network that is yours, or where you may."); tone: ear && ear.bad ? Look.bad : Look.warn
    keys: file ? [["ENTER", "Open"], ["ESC", "Back"]] : [["ENTER", ear && ear.sum.packets ? "Look" : "Start"], ["L", "Lessons"], ["P", "Practice"], ["O", "Open a file"], ["TAB", "Where"], ["ESC", "Close"]]
    onPress: k => s.act(k)
    function act(k) {
        if (file) { if (k === "ESC") { file = false; s.rest() } else if (k === "ENTER") { ear.openFile(path.text.trim()); file = false; ear.go("who") } return true }
        if (k === "UP" || k === "DOWN") at = (at + (k === "UP" ? 4 : 1)) % 5;
        else if (k >= "1" && k <= "5") { at = Number(k) - 1; go() }
        else if (k === "ENTER") go();
        else if (k === "O") { file = true; path.take() }
        else if (k === "TAB") { const up = ear.places.filter(p => p.up); if (up.length && !ear.live) ear.place = up[(up.findIndex(p => p.id === ear.place) + 1) % up.length].id }
        else return false;
        return true;
    }
    function go() {
        if (!ear.sum.packets && !ear.live) ear.listen();
        if (at === 0) ear.go("who"); else if (at === 4) ear.build(); else if (ear.sum.packets) ear.show(asks[at][3], asks[at][0]); else { ear.go("who"); ear.say("It listens now. Do the thing that you ask about, then press " + "ESC" + " and choose the question again.") }
    }
    Mono { size: 19; text: b.file ? "WHICH FILE?" : "WHAT DO YOU WANT TO KNOW?" }
    Field { id: path; y: 34; visible: b.file; mono: true; hint: "~/Captures/name.pcapng" }
    Column {
        visible: !b.file
        y: 30; width: parent.width
        Repeater { model: b.asks; Pick { required property var modelData; required property int index; height: Math.min(82, (b.mh - 130) / 5); mark: String(index + 1); name: modelData[0]; more: modelData[1]; code: modelData[2]; on: b.at === index; onClicked: { b.at = index; b.go() } } }
    }
    Rectangle {
        visible: !b.file && b.mh > 420
        y: parent.height - 88; width: parent.width; height: 80; color: Qt.alpha(Look.info, 0.05); border { width: 1.4; color: Look.info }
        Word { x: 24; base: 36; size: 29; text: "New to this? Learn it here."; color: Look.info }
        Word { x: 24; base: 64; size: 22; font.weight: Font.Medium; text: b.ear ? b.ear.lessons.length + " short lessons with real packets. " + (b.ear.learned.length ? b.ear.learned.length + " are done." : "The first one takes a minute.") : "" }
        Mono { x: parent.width - 44; base: 38; size: 21; text: "L"; color: Look.info }
        MouseArea { anchors.fill: parent; onClicked: b.ear.learn() }
    }
    facts: Column {
        width: parent.width; spacing: 4
        Item { width: parent.width; height: 150; Title { anchors.centerIn: parent; size: 92; text: Look.tr("通信") } }
        Mono { size: 19; text: "WHERE TO LISTEN" }
        Repeater { model: b.ear ? b.ear.places.slice(0, 6) : []; Fact { required property var modelData; name: modelData.id + (modelData.name ? ", " + modelData.name : ""); value: b.ear.place === modelData.id ? "here" : modelData.up ? "" : "not connected"; tint: modelData.up ? Look.num : Look.line; MouseArea { anchors.fill: parent; onClicked: if (modelData.up && !b.ear.live) b.ear.place = modelData.id } } }
        Item { width: 1; height: 18 }
        Mono { size: 19; text: "THE COMMAND" }
        Mono { size: 19; text: "tshark -i " + (b.ear ? b.ear.place : ""); color: Look.ink }
        Word { width: parent.width; wrapMode: Text.Wrap; topPadding: 14; size: 23; font.weight: Font.Medium; opacity: 0.85; text: "It only listens. It sends nothing. The record stays in memory, at most 100 MB, and is gone when you close this window. S saves it." }
    }
}
