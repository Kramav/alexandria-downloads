import QtQuick
import qs.kit
import "Geo.js" as Geo
Poly { property real r: 10; property bool full: true; property color color: Look.line; width: r * 1.74; height: r * 2; points: Geo.hex(r * 0.87, r, r); fill: full ? color : "transparent"; stroke: full ? "transparent" : color; line: 1.4 }
