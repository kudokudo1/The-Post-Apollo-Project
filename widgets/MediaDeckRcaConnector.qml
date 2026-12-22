import QtQuick
import "../components"
import "MediaDeckRubberProfile.js" as RubberProfile
import "MediaDeckRcaGeometry.js" as Rca
import "MediaDeckJackDimensions.js" as Jack

// Visual RCA contact, reusable for rack art or a future typed ApolloSong head.
// Nominal male housing points upward (single pin + surrounding shield);
// unlike a TRS barrel, the shield itself mates around a female collar.
Item {
    id: connector
    required property string channel
    property bool plugFace: false
    property bool seated: false // True only after an actual compatible fit
    property color cordJacket: Colors.dark
    property var cordRoundJacket: RubberProfile.rounded(cordJacket,
        Qt.tint(cordJacket,Qt.rgba(.57,.46,.68,.25)))
    readonly property var spec: Rca.itemFor(channel)
    readonly property string connectorKind: "rca"
    readonly property real plugShoulder: 10
    readonly property real gripScale: width / Jack.barrelSpan
    readonly property real paintedBottomLip: socketMount.item?.paintedBottomLip ?? height * (6.4/6)
    readonly property point contactCenter: Qt.point(width/2, plugFace ? 1.5 : paintedBottomLip)
    implicitWidth: plugFace ? Jack.barrelSpan * Jack.normalScale : Jack.collarSpan
    implicitHeight: plugFace ? plugShoulder + (Jack.barrelLength - 6) * Jack.normalScale + 4 : Jack.collarDepth
    Accessible.ignored: plugFace
    Accessible.name: spec ? spec.label + " RCA" : ""
    Accessible.description: "Visual connector; no signal is routed"

    Canvas {
        id: ink
        anchors.fill: parent
        visible: connector.plugFace
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx=getContext("2d");
            ctx.reset();
            const row=connector.spec;
            if (!connector.plugFace || !row || width <= 0 || height <= 0) return;
            ctx.translate((width-14)/2,0);
            function oval(x,y,w,h,fill,stroke) {
                ctx.beginPath();
                ctx.ellipse(x,y,w,h);
                ctx.fillStyle=fill;
                ctx.fill();
                if (stroke) {
                    ctx.strokeStyle=stroke;
                    ctx.lineWidth=.55;
                    ctx.stroke();
                }
            }
            function silver(left,right) {
                const g=ctx.createLinearGradient(left,0,right,0);
                g.addColorStop(0,"#4f505a");
                g.addColorStop(.24,"#dadbe0");
                g.addColorStop(.58,"#9296a2");
                g.addColorStop(.86,"#e9e9e9");
                g.addColorStop(1,"#464754");
                return g;
            }
            const cordY=connector.plugShoulder + (Jack.barrelLength-7) * connector.gripScale;
            const rubber=ctx.createLinearGradient(5.6,0,8.4,0);
            rubber.addColorStop(0,connector.cordJacket);
            for (const layer of connector.cordRoundJacket) {
                const shoulder=(1-layer.extent)/2;
                rubber.addColorStop(shoulder,layer.ink);
                rubber.addColorStop(1-shoulder,layer.ink);
            }
            rubber.addColorStop(1,connector.cordJacket);
            ctx.fillStyle=rubber; ctx.fillRect(5.6,cordY,2.8,Math.max(0,height-cordY));
            // The socket swallows the entire pin and crown once seated.
            // The molded shoulder remains at the physical mouth.
            if (!connector.seated) {
                // Slotted spring prongs rise from the same grounded ring.
                const metal=silver(1.9,12.1);
                ctx.fillStyle=metal; ctx.fillRect(1.9,8.3,10.2,3.2);
                oval(2.15,3.5,9.7,3.2,"#24242e","#555864");
                const prongs = [{x:1.9,top:4.3,w:2.4},{x:5.53,top:5.0,w:2.94},
                                {x:9.7,top:4.3,w:2.4}];
                for (const part of prongs) {
                    ctx.beginPath();
                    ctx.moveTo(part.x,9.9);ctx.lineTo(part.x,part.top+.5);
                    ctx.quadraticCurveTo(part.x+.18,part.top,part.x+.58,part.top);
                    ctx.lineTo(part.x+part.w-.52,part.top);
                    ctx.quadraticCurveTo(part.x+part.w,part.top,part.x+part.w,part.top+.55);
                    ctx.lineTo(part.x+part.w,9.9);ctx.closePath();
                    ctx.fillStyle=silver(part.x,part.x+part.w);ctx.fill();
                }
            }

        }
        Connections {
            target: connector
            function onSpecChanged() { ink.requestPaint(); }
            function onPlugFaceChanged() { ink.requestPaint(); }
            function onSeatedChanged() { ink.requestPaint(); }
            function onCordJacketChanged() { ink.requestPaint(); }
            function onCordRoundJacketChanged() { ink.requestPaint(); }
        }
    }
    // Match the exposed normal 3.5 mm pin, excluding its embedded
    // shoulder. This only changes paint; the crown and seat stay put.
    Rectangle {
        objectName: "rcaCenterContact"
        readonly property real bushingY: 6.2
        width: 2.4
        height: Jack.trsPinLength - Jack.barrelPaintedShoulder
        x: (connector.width - width) / 2
        y: bushingY - height
        radius: .75
        z: 1
        visible: connector.plugFace && !!connector.spec && !connector.seated
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#4f505a" }
            GradientStop { position: .42; color: "#dadbe0" }
            GradientStop { position: .69; color: "#9296a2" }
            GradientStop { position: .89; color: "#e9e9e9" }
            GradientStop { position: 1; color: "#464754" }
        }
    }
    Loader {
        id: socketMount
        anchors.fill: parent
        active: !connector.plugFace && !!connector.spec
        sourceComponent: MediaDeckJackSocket {
            horizontal: true
            artworkSource: "../assets/icons/hifi-rca-" + connector.channel + "-socket.svg"
        }
    }
    Loader {
        active: connector.plugFace && !!connector.spec
        x: 0
        y: connector.plugShoulder - 6 * connector.gripScale
        transform: Scale { xScale: connector.gripScale; yScale: connector.gripScale }
        sourceComponent: MediaDeckJackBarrel {
            width: Jack.barrelSpan
            height: Jack.barrelLength
            artworkSource: "../assets/icons/hifi-rca-" + connector.channel + "-barrel.svg"
        }
    }

}
