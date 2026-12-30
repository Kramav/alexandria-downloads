import QtQuick
import qs.kit
import "Pictures.js" as Pictures
// The picture of one alarm. It moves only while somebody can see it large; the small form has fewer lines.
Canvas {
    id: c
    property string show: ""
    property real u: 1                    // a reading from 0 to 1
    property int m: 1                     // or a count
    property bool small: false
    property bool still: !Look.motion
    property real size: 1
    readonly property double start: Date.now()
    renderStrategy: Canvas.Cooperative
    readonly property string sum: [show, u, m, small, size, width, height, Look.alert, Look.ink].join()
    onSumChanged: requestPaint()
    onAvailableChanged: requestPaint()
    Timer { interval: c.small ? 200 : 66; repeat: true; running: c.visible && !c.still; onTriggered: c.requestPaint() }
    onPaint: {
        const g = getContext("2d"); g.reset(); g.clearRect(0, 0, width, height);
        Pictures.draw(g, show, width, height, size, still ? 1.2 : (Date.now() - start) / 1000, small, u, m, "" + Look.alert, "" + Look.ink, "" + Qt.tint("white", Qt.alpha(Look.alert, 0.22)), 1);
    }
}
