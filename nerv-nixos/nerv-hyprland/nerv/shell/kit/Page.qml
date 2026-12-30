import QtQuick
import qs.kit
// One screen in units of the design: 1920 wide, and as high as the screen really is. No empty strips above or below.
// The left column starts at the edge x = 0, the MAGI stand at (cx, cy), the clock at the right edge.
// Every screen uses these places, so nothing jumps from the login to the wall or from the wall to the lock.
Item {
    id: p
    default property alias inside: room.data
    property alias light: room.opacity
    readonly property bool tall: height > width
    readonly property real unit: Math.max(0.01, tall ? width / 1080 : Math.min(width / 1920, height / 1000))
    readonly property real wide: width / unit
    readonly property real high: height / unit
    readonly property real roof: 44 / unit                  // the bar is always 44 points high
    readonly property real cx: tall ? 540 : 830 + (wide - 830) * 0.468
    readonly property real cy: tall ? high * 0.56 : roof + (high - 14 - roof) / 2 + 8
    readonly property real k: Math.max(0.5, Math.min(0.98, (high - roof) / 1180))      // size of the MAGI. Never near 0, not even before the screen has a size: that would mean thousands of cells
    readonly property real head: roof + 48               // the first line
    readonly property real field: roof + 158             // the upper line of a field or a list
    Item { id: room; width: p.wide; height: p.high; scale: p.unit; transformOrigin: Item.TopLeft }
}
