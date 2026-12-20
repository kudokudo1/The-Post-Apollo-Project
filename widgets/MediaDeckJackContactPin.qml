import QtQuick

// Draw the male TRS pin forward from the physical shoulder at local y=0.
// Its shaft silhouette and metal finish have no effect on socket geometry.
Item {
    id: pin
    width: 8.5
    height: 14
    property real shoulderY: 0
    y: shoulderY - height
    transformOrigin: Item.Bottom

    Canvas {
        objectName: "mediaDeckJackContactMetal"
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.scale(width / 8.5, height / 14);
            const metal = ctx.createLinearGradient(.5, 0, 8, 0);
            metal.addColorStop(0, "#665d70");
            metal.addColorStop(.23, "#a79bad");
            metal.addColorStop(.48, "#faf5fb");
            metal.addColorStop(.64, "#d2cbd6");
            metal.addColorStop(.83, "#a9a0af");
            metal.addColorStop(1, "#695f71");
            ctx.beginPath();
            ctx.moveTo(.55, 14);
            ctx.lineTo(.55, 4.75);
            ctx.lineTo(1.75, 3.75);
            ctx.quadraticCurveTo(.95, 3.1, 1.55, 2.45);
            ctx.lineTo(3.45, .55);
            ctx.quadraticCurveTo(4.25, -.3, 5.05, .55);
            ctx.lineTo(6.95, 2.45);
            ctx.quadraticCurveTo(7.55, 3.1, 6.75, 3.75);
            ctx.lineTo(7.95, 4.75);
            ctx.lineTo(7.95, 14);
            ctx.closePath();
            ctx.fillStyle = metal;
            ctx.fill();
            ctx.strokeStyle = "#514658";
            ctx.lineWidth = .55;
            ctx.stroke();
        }
    }
    Repeater {
        model: [5.2, 9.45]
        Rectangle {
            required property real modelData
            required property int index
            objectName: "mediaDeckJackInsulatorBand_" + index
            x: .55
            y: modelData
            width: pin.width - 1.1
            height: 1.6
            radius: .35
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#241a2b" }
                GradientStop { position: .52; color: "#45384b" }
                GradientStop { position: 1; color: "#241a2b" }
            }
        }
    }
}
