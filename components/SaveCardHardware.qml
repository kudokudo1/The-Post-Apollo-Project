import QtQuick

// Physical housing for the original SAVE artwork. The SVG remains the
// exact shared SaveButton face; the backing is presentation, not a device.
Item {
    id: card
    property string documentSelectionRole:"exclude"
    implicitWidth: 60
    implicitHeight: 76
    readonly property real faceWidth: width * 56 / 60
    readonly property real faceHeight: height * 72 / 76
    property string assignedLabel: ""
    property bool held: false
    property bool hovered: false

    Canvas {
        id: body
        anchors.fill: parent
        antialiasing: true
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        function outline(c) {
            c.beginPath();
            c.moveTo(7.5,4); c.lineTo(50,4); c.lineTo(58,12);
            c.lineTo(58,24.75); c.lineTo(56.1,24.75); c.lineTo(56.1,28.25);
            c.lineTo(58,28.25); c.lineTo(58,70.74); c.lineTo(56.5,72);
            c.lineTo(7.5,72); c.lineTo(6,70.74); c.lineTo(6,35.45);
            c.lineTo(9.6,35.45); c.lineTo(9.6,18.55); c.lineTo(6,18.55);
            c.lineTo(6,5.26); c.closePath();
        }
        onPaint: {
            const c=getContext("2d");
            c.reset();
            c.scale(width/60,height/76);
            c.translate(-4,-2);
            // The same silhouette extrudes towards the lower-right.
            for (let i=4; i>0; --i) {
                c.save(); c.translate(i*.72,i*.78);
                outline(c);
                c.fillStyle=i===4 ? "#100b16" : i===3 ? "#2a1f32" : "#3d2d47";
                c.fill(); c.restore();
            }
            outline(c);
            const plastic=c.createLinearGradient(6,4,58,72);
            plastic.addColorStop(0,"#493751");
            plastic.addColorStop(.21,"#241a30");
            plastic.addColorStop(.7,"#1b1224");
            plastic.addColorStop(1,"#36283f");
            c.fillStyle=plastic; c.fill();
            c.strokeStyle="#0f0a15"; c.lineWidth=1.5; c.stroke();
            // Molded edge catches light in the cut, behind the original ink.
            c.save(); c.translate(.65,.65);
            outline(c); c.strokeStyle="#786780"; c.lineWidth=.55; c.stroke();
            c.restore();
        }
    }
    Image {
        objectName: "saveCardOriginalArtwork"
        width: card.faceWidth
        height: card.faceHeight
        source: "../assets/icons/save-card.svg"
        sourceSize: Qt.size(Math.ceil(width*3),Math.ceil(height*3))
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
    // The authored white strip is x=11..53, y=49.4..56 in the
    // SVG's viewBox (4,2,56,72), plus its label group x=.85.
    GohuText {
        objectName: "saveCardAssignedLabel"
        x: card.faceWidth*7.85/56
        y: card.faceHeight*47.4/72
        width: card.faceWidth*42/56
        height: card.faceHeight*6.6/72
        visible: text.length > 0
        text: card.assignedLabel
        color: "#16051f"
        font.bold: true
        font.pixelSize: Math.max(4, height*.8)
        minimumPixelSize: 4
        fontSizeMode: Text.HorizontalFit
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
