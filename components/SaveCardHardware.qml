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
            // The existing front silhouette remains exact. A continuous
            // 3px molded return reveals depth at the true lower/right edges.
            c.save(); c.translate(2.8,3.1);
            outline(c); c.fillStyle="#100b16"; c.fill(); c.restore();
            c.save(); c.translate(1.9,2.2);
            outline(c); c.fillStyle="#382b43"; c.fill(); c.restore();
            c.save(); c.translate(.9,1.1);
            outline(c); c.fillStyle="#5b4a67"; c.fill(); c.restore();
            // A dark edge seam and tiny recessed contact ends: this is
            // an edge detail, not contacts painted across the SAVE face.
            c.beginPath(); c.moveTo(10,72.35); c.lineTo(55.8,72.35);
            c.strokeStyle="#17101d"; c.lineWidth=.65; c.stroke();
            for (let pin=0; pin<9; ++pin) {
                const x=12.5+pin*4.45;
                const edge=c.createLinearGradient(x,72.05,x,74.5);
                edge.addColorStop(0,"#372c21");
                edge.addColorStop(.48,"#a78a52");
                edge.addColorStop(1,"#53422d");
                c.fillStyle=edge; c.fillRect(x,72.15,2.7,1.65);
            }
            outline(c);
            const plastic=c.createLinearGradient(6,4,58,72);
            plastic.addColorStop(0,"#51425b");
            plastic.addColorStop(.13,"#30243a");
            plastic.addColorStop(.54,"#21172b");
            plastic.addColorStop(1,"#392b43");
            c.fillStyle=plastic; c.fill();
            c.strokeStyle="#0f0a15"; c.lineWidth=1.5; c.stroke();
            // Molded edge catches light in the cut, behind the original ink.
            c.save(); c.translate(.65,.65);
            outline(c); c.strokeStyle="#786780"; c.lineWidth=.55; c.stroke();
            c.restore();
            // Low-energy bevel on the face's chamfer and leading edges;
            // same shape, not another white outline or larger hit region.
            c.beginPath(); c.moveTo(8.5,5.6); c.lineTo(49.5,5.6);
            c.lineTo(56.4,12.5); c.strokeStyle="#73627e"; c.lineWidth=.7; c.stroke();
            c.beginPath(); c.moveTo(7.8,37); c.lineTo(7.8,69.7);
            c.lineTo(9,70.45); c.strokeStyle="#4c3b59"; c.lineWidth=.65; c.stroke();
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
