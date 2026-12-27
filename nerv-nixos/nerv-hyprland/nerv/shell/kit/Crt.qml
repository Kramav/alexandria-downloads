import QtQuick
import qs.kit
// The old-monitor effect of the amber look: dark lines and dark corners. Drawn once, then only shown.
Canvas {
    visible: Look.crt
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const g = getContext("2d"), w = width, h = height;
        g.reset();
        g.fillStyle = "rgba(0,0,0,0.25)";
        for (let y = 0; y < h; y += 3) g.fillRect(0, y, w, 1);
        const v = g.createRadialGradient(w / 2, h / 2, Math.min(w, h) * 0.5, w / 2, h / 2, Math.hypot(w, h) / 2);
        v.addColorStop(0, "rgba(0,0,0,0)"); v.addColorStop(1, "rgba(0,0,0,0.6)");
        g.fillStyle = v; g.fillRect(0, 0, w, h);
    }
}
