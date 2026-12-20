import QtQuick

Canvas {
    id: housing
    property bool hovered: false
    MediaDeckHeadSeamLight {
        front: housing.collarShoulder
        rear: housing.height - 1
        scaleFactor: Math.min(1, housing.width / 30)
        held: housing.held
        hovered: housing.hovered
    }
    property bool held: false
    property real collarShoulder: 5.8
    onCollarShoulderChanged: requestPaint()
    // Original detachable mic: a tapered metal neck, recessed perforations and a solid end cap.
    readonly property int footDepth: Math.max(5, Math.min(9, Math.round(height * 0.24)))
    readonly property real footTop: height - footDepth - 1
    readonly property real neckBottom: Math.min(14, Math.max(10, Math.round(height * 0.39)))
    readonly property real neckNarrow: Math.min(width - 3, Math.min(width * 0.88, Math.max(23, width * 0.69)))
    readonly property real neckBroad: Math.min(width - 1, Math.max(neckNarrow + 1, width * 0.89))
    onAvailableChanged: if (available) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        if (height < 13) return;
        function profile(l, t, r, b, rad) {
            ctx.beginPath();
            ctx.moveTo(l + rad, t);
            ctx.lineTo(r - rad, t);
            ctx.quadraticCurveTo(r, t, r, t + rad);
            ctx.lineTo(r, b - rad);
            ctx.quadraticCurveTo(r, b, r - rad, b);
            ctx.lineTo(l + rad, b);
            ctx.quadraticCurveTo(l, b, l, b - rad);
            ctx.lineTo(l, t + rad);
            ctx.quadraticCurveTo(l, t, l + rad, t);
            ctx.closePath();
        }
        // A truncated pyramid belongs to the mic itself, between the
        // fixed socket and the wider grille. The whole contour detaches.
        const mid = width / 2, near = neckNarrow / 2, far = neckBroad / 2;
        const top = collarShoulder, bottom = neckBottom + 0.7;
        ctx.beginPath();
        ctx.moveTo(mid - near, top);
        ctx.lineTo(mid + near, top);
        ctx.lineTo(mid + far, bottom);
        ctx.lineTo(mid - far, bottom);
        ctx.closePath();
        const neck = ctx.createLinearGradient(mid - far, top, mid + far, bottom);
        neck.addColorStop(0, "#423747");
        neck.addColorStop(0.56, "#65576d");
        neck.addColorStop(1, "#9b88a2");
        ctx.fillStyle = neck;
        ctx.fill();
        ctx.strokeStyle = "#2e2234";
        ctx.lineWidth = 0.8;
        ctx.stroke();
        // Side facets catch different amounts of light without a halo.
        ctx.beginPath();
        ctx.moveTo(mid + near - 2.8, top + 0.7);
        ctx.lineTo(mid + near - 0.5, top + 0.7);
        ctx.lineTo(mid + far - 0.6, bottom);
        ctx.lineTo(mid + far - 4.4, bottom);
        ctx.closePath();
        ctx.fillStyle = "rgba(182,164,193,0.60)";
        ctx.fill();
        ctx.beginPath();
        ctx.moveTo(mid - near + 0.5, top + 0.6);
        ctx.lineTo(mid - near + 3, top + 0.6);
        ctx.lineTo(mid - far + 3.4, bottom);
        ctx.lineTo(mid - far + 0.5, bottom);
        ctx.closePath();
        ctx.fillStyle = "rgba(22,14,29,0.48)";
        ctx.fill();

        profile(1, neckBottom, width - 1, height - 1, 4);
        const steel = ctx.createLinearGradient(0, 0, width, 0);
        steel.addColorStop(0, "#28202c");
        steel.addColorStop(0.21, "#514656");
        steel.addColorStop(0.49, "#655a69");
        steel.addColorStop(0.78, "#493e4e");
        steel.addColorStop(1, "#28202c");
        ctx.fillStyle = steel;
        ctx.fill();
        ctx.strokeStyle = "#201723";
        ctx.stroke();
        ctx.save();
        ctx.clip();
        for (let row = 0, y = neckBottom + 2.5; y < footTop - 1; ++row, y += 2.8) {
            for (let x = 2.6 + (row % 2) * 1.4; x < width - 2; x += 2.8) {
                ctx.beginPath();
                ctx.arc(x, y + 0.4, 0.65, 0, Math.PI * 2);
                ctx.fillStyle = "#897d90";
                ctx.fill();
                ctx.beginPath();
                ctx.arc(x, y, 0.61, 0, Math.PI * 2);
                ctx.fillStyle = "#251b29";
                ctx.fill();
            }
        }
        const seat = ctx.createLinearGradient(0, neckBottom, 0, neckBottom + 10.5);
        seat.addColorStop(0, "rgba(15,8,20,0.51)");
        seat.addColorStop(0.40, "rgba(15,8,20,0.22)");
        seat.addColorStop(0.76, "rgba(15,8,20,0.06)");
        seat.addColorStop(1, "rgba(15,8,20,0)");
        ctx.fillStyle = seat;
        ctx.fillRect(1, neckBottom, width - 2, Math.max(0, Math.min(10.5, footTop - neckBottom)));

        // Distinct lower end cap. Keep this solid rather than letting the
        // perforations run to the bottom lip, and carry it with the mic.
        const foot = ctx.createLinearGradient(0, footTop, width * 0.6, height);
        foot.addColorStop(0, "#33283a");
        foot.addColorStop(0.50, "#4e4054");
        foot.addColorStop(0.82, "#615466");
        foot.addColorStop(1, "#2b2231");
        ctx.fillStyle = foot;
        ctx.fillRect(1, footTop, width - 2, footDepth);
        ctx.fillStyle = "#241a2b";
        ctx.fillRect(2, footTop, width - 4, 1);
        ctx.fillStyle = "rgba(158,140,166,0.52)";
        ctx.fillRect(width * 0.18, footTop + 1.15, width * 0.63, 0.7);
        ctx.restore();
        // Deep edge, then a slim reverse reflection inside the rolled lip.
        ctx.beginPath();
        ctx.moveTo(width - 1.6, neckBottom + 2.5);
        ctx.lineTo(width - 1.6, height - 5);
        ctx.quadraticCurveTo(width - 1.6, height - 1.6, width - 5.2, height - 1.6);
        ctx.lineTo(width * 0.32, height - 1.6);
        ctx.lineWidth = 1.55;
        ctx.strokeStyle = "rgba(25,16,32,0.76)";
        ctx.stroke();
        ctx.beginPath();
        ctx.moveTo(width - 3.2, height * 0.58);
        ctx.lineTo(width - 3.2, height - 5.4);
        ctx.quadraticCurveTo(width - 3.2, height - 3.1, width - 5.7, height - 3.1);
        ctx.lineTo(width * 0.38, height - 3.1);
        const reflection = ctx.createLinearGradient(width * 0.35, height, width, height * 0.52);
        reflection.addColorStop(0, "rgba(136,120,146,0)");
        reflection.addColorStop(0.55, "#93829d");
        reflection.addColorStop(1, "rgba(136,120,146,0.1)");
        ctx.lineWidth = 0.85;
        ctx.strokeStyle = reflection;
        ctx.stroke();
    }
}
