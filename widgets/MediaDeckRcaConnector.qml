import QtQuick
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
    readonly property var spec: Rca.itemFor(channel)
    readonly property string connectorKind: "rca"
    readonly property real plugShoulder: 10
    readonly property real gripScale: width / Jack.barrelSpan
    readonly property point contactCenter: Qt.point(width/2, plugFace ? 1.5 : height * .61)
    implicitWidth: plugFace ? Jack.barrelSpan * Jack.normalScale : Rca.diameter
    implicitHeight: plugFace ? plugShoulder + (Jack.barrelLength - 6) * Jack.normalScale + 4 : 8
    Accessible.ignored: plugFace
    Accessible.name: spec ? spec.label + " RCA" : ""
    Accessible.description: "Visual connector; no signal is routed"

    Canvas {
        id: ink
        anchors.fill: parent
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx=getContext("2d");
            ctx.reset();
            const row=connector.spec;
            if (!row || width <= 0 || height <= 0) return;
            if (connector.plugFace) ctx.translate((width-14)/2,0);
            else ctx.scale(width/14,height/8);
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
            if (!connector.plugFace) {
                // An inset center opening with metallic shield and isolator.
                ctx.fillStyle="#282735"; ctx.fillRect(.6,0,12.8,3.6);
                oval(.5,1,13,6.4,silver(.5,13.5),"#33333c");
                oval(2.2,2.15,9.6,4.3,row.dark);
                oval(2.7,2.6,8.6,3.5,row.ink);
                oval(5.05,3.0,3.9,3.0,"#18171f","#454454");
                oval(5.75,3.4,2.5,2.2,"#090811");
                return;
            }

            const cordY=connector.plugShoulder + (Jack.barrelLength-7) * connector.gripScale;
            ctx.fillStyle="#2d2d37"; ctx.fillRect(5.6,cordY,2.8,Math.max(0,height-cordY));
            // The socket swallows the entire pin and crown once seated.
            // The molded shoulder remains at the physical mouth.
            if (!connector.seated) {
                // Slotted spring prongs rise from the same grounded ring.
                const metal=silver(1.9,12.1);
                ctx.fillStyle=metal; ctx.fillRect(1.9,8.3,10.2,3.2);
                oval(2.15,3.5,9.7,3.2,"#24242e","#555864");
                const prongs = [{x:1.9,top:4.3,w:2.65},{x:5.4,top:5.0,w:3.2},
                                {x:9.45,top:4.3,w:2.65}];
                for (const part of prongs) {
                    ctx.beginPath();
                    ctx.moveTo(part.x,9.9);ctx.lineTo(part.x,part.top+.5);
                    ctx.quadraticCurveTo(part.x+.18,part.top,part.x+.58,part.top);
                    ctx.lineTo(part.x+part.w-.52,part.top);
                    ctx.quadraticCurveTo(part.x+part.w,part.top,part.x+part.w,part.top+.55);
                    ctx.lineTo(part.x+part.w,9.9);ctx.closePath();
                    ctx.fillStyle=silver(part.x,part.x+part.w);ctx.fill();
                }
                const center=silver(5.8,8.2); // center contact is neutral metal, never channel-colored
                ctx.fillStyle=center; ctx.fillRect(5.8,1.5,2.4,4.7);
                oval(5.8,.8,2.4,1.6,center);
            }

        }
        Connections {
            target: connector
            function onSpecChanged() { ink.requestPaint(); }
            function onPlugFaceChanged() { ink.requestPaint(); }
            function onSeatedChanged() { ink.requestPaint(); }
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
