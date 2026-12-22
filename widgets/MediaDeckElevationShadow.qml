import QtQuick
import "MediaDeckElevationLighting.js" as Light

// Paint-only; all ownership, mount geometry and input stay with the caller.
Canvas {
    id: shadow
    enabled: false
    property color ink: "#16051f"
    property rect body: Qt.rect(0, 0, width, height)
    property real elevation: 0
    property real gap: 0
    property string occludedEdge: ""
    property bool receivesDeckShade: false
    property bool occlusionOnly: false
    readonly property var profile: Light.profile(elevation, gap, receivesDeckShade)
    onInkChanged: requestPaint()
    onBodyChanged: requestPaint()
    onProfileChanged: requestPaint()
    onOccludedEdgeChanged: requestPaint()
    onOcclusionOnlyChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        if (body.width < 2 || body.height < 2) return;
        if (occlusionOnly) {
            if (!occludedEdge || profile.contact <= 0) return;
            const side = occludedEdge !== "top";
            const reach = Math.min(profile.contactReach, side ? body.width : body.height);
            if (reach <= 0) return;
            const edge = occludedEdge === "right" ? body.x + body.width : side ? body.x : body.y;
            const sign = occludedEdge === "right" ? -1 : 1;
            const g = side ? ctx.createLinearGradient(edge, 0, edge + reach * sign, 0)
                : ctx.createLinearGradient(0, edge, 0, edge + reach);
            g.addColorStop(0, Qt.alpha(ink, profile.contact));
            g.addColorStop(.52, Qt.alpha(ink, profile.contact * .31));
            g.addColorStop(1, Qt.alpha(ink, 0));
            ctx.fillStyle = g;
            const trim = Math.min(5, (side ? body.height : body.width) * .15);
            if (side) ctx.fillRect(sign < 0 ? edge - reach : edge, body.y + trim, reach, body.height - trim * 2);
            else ctx.fillRect(body.x + trim, edge, body.width - trim * 2, reach);
            return;
        }
        for (let i = 8; i > 0; --i) {
            const u = i / 8;
            const pad = profile.spread * u;
            const x = body.x - pad + profile.dx, y = body.y - pad + profile.dy;
            const w = body.width + pad * 2, h = body.height + pad * 2;
            const cut = Math.min(9 + .35 * pad, w / 2, h / 2);
            ctx.beginPath();
            ctx.moveTo(x + cut, y);
            ctx.lineTo(x + w - cut, y);
            ctx.lineTo(x + w, y + cut);
            ctx.lineTo(x + w, y + h - cut);
            ctx.lineTo(x + w - cut, y + h);
            ctx.lineTo(x + cut, y + h);
            ctx.lineTo(x, y + h - cut);
            ctx.lineTo(x, y + cut);
            ctx.closePath();
            const tone = ctx.createLinearGradient(0, y, 0, y+h);
            const weight = profile.alpha * (1.22-u) / 4.2;
            tone.addColorStop(0, Qt.alpha(ink, weight * .30));
            tone.addColorStop(.42, Qt.alpha(ink, weight * .62));
            tone.addColorStop(1, Qt.alpha(ink, weight));
            ctx.fillStyle = tone;
            ctx.fill();
        }
    }
}
