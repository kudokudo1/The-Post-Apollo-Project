import QtQuick

// Derived from Post-Apollo-CRT-TV/ReceiverDeck.qml @ 533f84baa45eee1188c065dd80593a880d509e91.
// Original Post-Apollo family code: PolyForm Noncommercial 1.0.0; see LICENSE.md.
// Extracted for shared use; original CRT source remains unchanged.
Canvas {
    property bool circularClip: false
    property bool capsuleClip: false
    property var clipPolygons: []
    property real straightCornerCut: 0
    property real roundedCornerRadius: 0
    property real straightTopCornerRise: straightCornerCut
    property real density: 0.072
    property real strength: 0.13
    property real mottleStrength: 0.055
    property color lightColor: "#FFFFFF"
    property color darkColor: "#000000"

    opacity: strength
    visible: opacity > 0
    antialiasing: true

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onClipPolygonsChanged: requestPaint()
    onCircularClipChanged: requestPaint()
    onCapsuleClipChanged: requestPaint()
    onStraightCornerCutChanged: requestPaint()
    onRoundedCornerRadiusChanged: requestPaint()
    onStraightTopCornerRiseChanged: requestPaint()
    onDensityChanged: requestPaint()
    onStrengthChanged: requestPaint()
    onMottleStrengthChanged: requestPaint()
    onLightColorChanged: requestPaint()
    onDarkColorChanged: requestPaint()
    Component.onCompleted: requestPaint()

    function hash(n) {
        var x = Math.sin(n * 12.9898 + 78.233) * 43758.5453;
        return x - Math.floor(x);
    }

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        const cut = Math.min(straightCornerCut, width / 2, height / 2);
        if (clipPolygons.length > 0) {
            ctx.beginPath();
            for (const polygon of clipPolygons) {
                if (polygon.length < 3) continue;
                ctx.moveTo(polygon[0][0], polygon[0][1]);
                for (let i = 1; i < polygon.length; ++i)
                    ctx.lineTo(polygon[i][0], polygon[i][1]);
                ctx.closePath();
            }
            ctx.clip();
        } else if (capsuleClip && width > 0 && height > 0) {
            const radius = Math.min(width,height) / 2;
            ctx.beginPath();
            ctx.roundedRect(0, 0, width, height, radius, radius);
            ctx.clip();
        } else if (circularClip && width > 0 && height > 0) {
            ctx.beginPath();
            ctx.arc(width / 2, height / 2, Math.min(width,height) / 2, 0, Math.PI * 2);
            ctx.clip();
        } else if (cut > 0) {
            const upper = Math.min(straightTopCornerRise, height / 2);
            ctx.beginPath();
            ctx.moveTo(cut, 0); ctx.lineTo(width - cut, 0);
            ctx.lineTo(width, upper); ctx.lineTo(width, height - cut);
            ctx.lineTo(width - cut, height); ctx.lineTo(cut, height);
            ctx.lineTo(0, height - cut); ctx.lineTo(0, upper);
            ctx.closePath();
            ctx.clip();
        } else if (roundedCornerRadius>0 && width>0 && height>0) {
            // Same Canvas roundedRect primitive as the existing capsule
            // path, with the actual surface's bounded uniform corner radius.
            const radius=Math.min(roundedCornerRadius,width/2,height/2);
            ctx.beginPath();
            ctx.roundedRect(0,0,width,height,radius,radius);
            ctx.clip();
        }

        // Broad, low-contrast mottling gives the face the uneven density
        // of molded plastic without looking like a screen effect.
        var patches = Math.max(5, Math.floor((width * height) / 12000));
        for (var p = 0; p < patches; ++p) {
            var hx = hash(p * 7 + 1);
            var hy = hash(p * 7 + 2);
            var hr = hash(p * 7 + 3);
            var hb = hash(p * 7 + 4);
            var cx = hx * width;
            var cy = hy * height;
            var radius = 10 + hr * 28;
            var g = ctx.createRadialGradient(cx, cy, 0, cx, cy, radius);
            var a = mottleStrength * (0.45 + hb * 0.55);
            var rgb = hb > 0.5 ? "255,255,255" : "0,0,0";
            g.addColorStop(0, "rgba(" + rgb + "," + a + ")");
            g.addColorStop(1, "rgba(" + rgb + ",0)");
            ctx.fillStyle = g;
            ctx.fillRect(cx - radius, cy - radius, radius * 2, radius * 2);
        }

        // Fine embedded grain.
        var step = 3;
        for (var y = 1; y < height - 1; y += step) {
            for (var x = 1; x < width - 1; x += step) {
                var seed = ((x * 73856093) ^ (y * 19349663)) >>> 0;
                var r = (seed % 1000) / 1000.0;
                if (r < density) {
                    var bright = ((seed >> 5) & 1) === 1;
                    ctx.fillStyle = bright ? lightColor : darkColor;
                    ctx.globalAlpha = 0.20 + (((seed >> 10) % 35) / 160.0);
                    var px = x + (seed % 2);
                    var py = y + ((seed >> 2) % 2);
                    ctx.fillRect(px, py, 1, 1);
                    if (((seed >> 7) % 13) === 0)
                        ctx.fillRect(px + 1, py, 1, 1);
                }
            }
        }
        ctx.globalAlpha = 1.0;
    }
}
