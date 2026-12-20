import QtQuick
import "MediaDeckJackDimensions.js" as JackDimensions

// Draw the male TRS pin forward from the physical shoulder at local y=0.
// Its shaft silhouette and metal finish have no effect on socket geometry.
Item {
    id: pin
    width: 10
    height: JackDimensions.trsPinLength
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
            ctx.scale(width / 10, height / 14);
            const metal = ctx.createLinearGradient(.5, 0, 9.5, 0);
            metal.addColorStop(0, "#665d70");
            metal.addColorStop(.23, "#a79bad");
            metal.addColorStop(.48, "#faf5fb");
            metal.addColorStop(.64, "#d2cbd6");
            metal.addColorStop(.83, "#a9a0af");
            metal.addColorStop(1, "#695f71");
            ctx.beginPath();
            ctx.moveTo(1.05, 14);
            ctx.lineTo(1.05, 5.05);
            ctx.lineTo(2.55, 4.25);
            ctx.lineTo(2.55, 3.8);
            ctx.lineTo(.85, 2.8);
            ctx.quadraticCurveTo(.3, 2.55, .9, 2.17);
            ctx.lineTo(4.3, .48);
            ctx.quadraticCurveTo(5, .05, 5.7, .48);
            ctx.lineTo(9.1, 2.17);
            ctx.quadraticCurveTo(9.7, 2.55, 9.15, 2.8);
            ctx.lineTo(7.45, 3.8);
            ctx.lineTo(7.45, 4.25);
            ctx.lineTo(8.95, 5.05);
            ctx.lineTo(8.95, 14);
            ctx.closePath();
            ctx.fillStyle = metal;
            ctx.fill();
            ctx.strokeStyle = "#514658";
            ctx.lineWidth = .55;
            ctx.stroke();
            // A broad face and a darker facet keep the diamond legible at
            // deck scale without turning it into a large needle tip.
            ctx.beginPath();
            ctx.moveTo(5, .5);
            ctx.lineTo(9.2, 2.51);
            ctx.lineTo(7.25, 3.64);
            ctx.lineTo(6.35, 2.55);
            ctx.closePath();
            ctx.fillStyle = "#988e9e";
            ctx.fill();
        }
    }
    Repeater {
        model: [5.65, 9.55]
        Rectangle {
            required property real modelData
            required property int index
            objectName: "mediaDeckJackInsulatorBand_" + index
            x: 1.05
            y: modelData * pin.height / 14
            width: pin.width - 2.1
            height: 1.6 * pin.height / 14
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
