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
    property bool rearFace: false
    onRearFaceChanged: body.requestPaint()

    Canvas {
        id: body
        anchors.fill: parent
        antialiasing: true
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        // One contour supplies the front and projected walls. Light comes
        // from the upper right, independently of the existing downward depth.
        readonly property var frontContour: [[7.5,4],[50,4],[58,12],[58,24.75],
            [56.1,24.75],[56.1,28.25],[58,28.25],[58,70.74],[56.5,72],
            [7.5,72],[6,70.74],[6,35.45],[9.6,35.45],[9.6,18.55],[6,18.55],[6,5.26]]
        readonly property var contour: card.rearFace ? frontContour.slice().reverse().map(p=>[64-p[0],p[1]]) : frontContour
        function outline(c) {
            c.beginPath();
            c.moveTo(contour[0][0],contour[0][1]);
            for (let i=1;i<contour.length;++i) c.lineTo(contour[i][0],contour[i][1]);
            c.closePath();
        }
        function litWalls(c) {
            const depthX=2.8,depthY=3.1;
            // Underpaint the swept solid, then shade each actual wall.
            // Adjacent antialiased quads cannot leave background pinholes
            // at a chamfer or a concave notch shoulder.
            for(let depth=4;depth>=0;--depth) {
                c.save();c.translate(depthX*depth/4,depthY*depth/4);
                outline(c);c.fillStyle="#241a2b";c.fill();c.restore();
            }
            for (let i=0;i<contour.length;++i) {
                const a=contour[i],b=contour[(i+1)%contour.length];
                const dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy);
                const nx=dy/len,ny=-dx/len;
                if (nx*depthX+ny*depthY<=0) continue;
                const light=Math.max(0,(nx-ny)/Math.SQRT2);
                const shade=(base,range)=>Math.round(base+range*light);
                const lit="rgb("+shade(39,82)+","+shade(28,76)+","+shade(48,91)+")";
                const wall=c.createLinearGradient((a[0]+b[0])/2,(a[1]+b[1])/2,
                    (a[0]+b[0])/2+depthX,(a[1]+b[1])/2+depthY);
                wall.addColorStop(0,lit);wall.addColorStop(1,"#130d19");
                c.beginPath();c.moveTo(a[0],a[1]);c.lineTo(b[0],b[1]);
                c.lineTo(b[0]+depthX,b[1]+depthY);c.lineTo(a[0]+depthX,a[1]+depthY);
                c.closePath();c.fillStyle=wall;c.fill();
            }
        }
        onPaint: {
            const c=getContext("2d");
            c.reset();
            c.scale(width/60,height/76);
            c.translate(-4,-2);
            // The existing front silhouette remains exact. A continuous
            // 3px molded return reveals depth at the true lower/right edges.
            litWalls(c);
            outline(c);
            const plastic=c.createLinearGradient(58,4,6,72);
            plastic.addColorStop(0,"#5b4a67");
            plastic.addColorStop(.2,"#382b44");
            plastic.addColorStop(.55,"#261b30");
            plastic.addColorStop(1,"#1a1223");
            c.fillStyle=plastic; c.fill();
            c.strokeStyle="#0f0a15"; c.lineWidth=1.5; c.stroke();
            // Molded edge catches light in the cut, behind the original ink.
            c.save(); c.translate(.65,.65);
            outline(c); c.strokeStyle="#35283f"; c.lineWidth=.55; c.stroke();
            c.restore();
            // Low-energy bevel on the face's chamfer and leading edges;
            // same shape, not another white outline or larger hit region.
            if (!card.rearFace) {
            c.beginPath(); c.moveTo(8.5,5.6); c.lineTo(49.5,5.6);
            c.lineTo(56.4,12.5); c.strokeStyle="#887492"; c.lineWidth=.7; c.stroke();
            c.beginPath(); c.moveTo(56.5,14); c.lineTo(56.5,23.8);
            c.moveTo(56.5,29.5); c.lineTo(56.5,69.2);
            c.strokeStyle="#73627e"; c.lineWidth=.65; c.stroke();
            c.beginPath(); c.moveTo(7.8,37); c.lineTo(7.8,69.7);
            c.lineTo(9,70.45); c.strokeStyle="#211627"; c.lineWidth=.65; c.stroke();
            }

            // The lock notch is molded into the actual shell. The original
            // magenta front mark remains, now seated in a dark socket.
            if (!card.rearFace) {
            c.save();
            // Return both shoulders to the same inner wall. The slim
            // cavity remains open outside the switch; these lips are on
            // the solid portion of the housing, not a bridge in the gap.
            c.beginPath();c.moveTo(6.4,18.55);c.lineTo(9.6,18.55);
            c.lineTo(11.1,20.05);c.lineTo(11.1,34.0);c.lineTo(9.6,35.45);
            c.lineTo(6.4,35.45);c.lineTo(7.7,34.25);c.lineTo(9.6,34.25);
            c.lineTo(9.6,19.75);c.lineTo(7.7,19.75);c.closePath();
            c.fillStyle="#3a2b43";c.fill();
            const recess=c.createLinearGradient(9.9,19.0,6.1,34.7);
            recess.addColorStop(0,"#241629");recess.addColorStop(.24,"#0a070d");recess.addColorStop(1,"#050307");
            c.fillStyle=recess;c.fillRect(8.65,18.9,1.75,15.8);
            c.strokeStyle="#140b1a";c.lineWidth=.6;c.strokeRect(8.7,19.1,1.5,15.2);
            c.beginPath();c.moveTo(8.8,19.15);c.lineTo(9.8,19.15);c.lineTo(9.8,33.6);
            c.strokeStyle="#705b7e";c.lineWidth=.45;c.stroke();
            c.beginPath();c.moveTo(6.05,21.2);c.lineTo(7.9,20.4);
            c.lineTo(8.9,21.1);c.lineTo(8.9,27.8);c.lineTo(7.9,28.1);
            c.lineTo(6.05,27.5);c.closePath();
            const switchLight=c.createLinearGradient(9,20,6,28);
            switchLight.addColorStop(0,"#f77be8");switchLight.addColorStop(.35,"#bb238f");
            switchLight.addColorStop(1,"#350b2b");c.fillStyle=switchLight;c.fill();
            c.strokeStyle="#3d1038";c.lineWidth=.45;c.stroke();
            c.restore();
            }

            // Full-size card contacts are on the rear chamfer-side leading
            // edge. The front is opaque; no contacts bleed through it.
            if(card.rearFace) {
                // The recessed outer rail follows the entire right side
                // and turns into the lock shoulders. No isolated plastic
                // pieces, and no material drawn across the lock opening.
                c.beginPath();c.moveTo(54.5,5.8);c.lineTo(56.5,5.8);
                c.lineTo(56.5,17.6);c.lineTo(55.55,20.1);
                c.lineTo(55.55,34.5);c.lineTo(56.5,36.5);
                c.lineTo(56.5,69.1);c.lineTo(54.7,70.5);
                c.lineTo(52.7,70.5);c.lineTo(54.3,68.2);
                c.lineTo(54.3,36.3);c.lineTo(52.9,34.45);
                c.lineTo(52.9,20.1);c.lineTo(54.5,17.15);c.closePath();
                const sideRail=c.createLinearGradient(57,6,52,70);
                sideRail.addColorStop(0,"#53415e");sideRail.addColorStop(.25,"#22182c");
                sideRail.addColorStop(.61,"#160f1e");sideRail.addColorStop(1,"#241a2b");
                c.fillStyle=sideRail;c.fill();
                // Preserve the exact original rectangular opening.
                // Shadow is a surface color drawn on the solid upper
                // shoulder, never additional plastic inside the hole.
                c.save();
                c.globalCompositeOperation="source-atop";
                outline(c);c.clip();
                c.beginPath();c.moveTo(6,22.6);c.lineTo(6.8,22.6);
                c.lineTo(6.8,23.7);c.lineTo(8.95,23.7);
                c.lineTo(8.95,24.75);c.lineTo(6,24.75);c.closePath();
                const shadow=c.createLinearGradient(7.8,23.5,7.8,24.75);
                shadow.addColorStop(0,"#24182d");shadow.addColorStop(1,"#100b17");
                c.fillStyle=shadow;c.fill();
                c.restore();

                // A shared contact inset follows the precise upper-left
                // chamfer, keeping a continuous material lip outside it.
                // Its right shoulder steps inward above the lock recess.
                function contactInset() {
                    c.beginPath();c.moveTo(8.2,12.9);c.lineTo(15.9,5.15);
                    c.lineTo(56.15,5.15);c.lineTo(56.15,17.7);
                    c.lineTo(15.05,17.7);c.lineTo(15.05,22.55);
                    c.lineTo(9.15,22.55);c.lineTo(8.2,21.6);c.closePath();
                }
                contactInset();
                const inset=c.createLinearGradient(56,6,10,25);
                inset.addColorStop(0,"#24192a");inset.addColorStop(.55,"#130c19");
                inset.addColorStop(1,"#08050d");
                c.fillStyle=inset;c.fill();
                c.strokeStyle="#55435f";c.lineWidth=.55;c.stroke();
                // The special first chamfer-side contact has its own
                // dropped trailing datum. Only the remaining eight share
                // y=16.44. Their top edges rise within the existing
                // safe field: the third regular contact is the tallest.
                // The leftmost regular retains its full chamfer clearance.
                // Keep the full contact stack away from the molded bevel:
                // the safe field is inset from the actual chamber stroke.
                function contactSafeInset() {
                    c.beginPath();c.moveTo(8.68,13.1);c.lineTo(16.10,5.65);
                    c.lineTo(55.85,5.65);c.lineTo(55.85,17.25);
                    c.lineTo(14.65,17.25);c.lineTo(14.65,22.10);
                    c.lineTo(9.35,22.10);c.lineTo(8.68,21.40);c.closePath();
                }
                const pockets=[
                    [9.55,12.2,5.20,21.55],
                    [14.72,7.00,5.28,17.16],
                    [20.18,6.55,5.28,17.16],
                    [25.64,5.85,5.28,17.16],
                    [31.10,6.15,5.28,17.16],
                    [36.56,6.08,5.28,17.16],
                    [42.02,6.65,5.28,17.16],
                    [47.48,6.20,4.90,17.16],
                    [52.46,6.70,3.39,17.16]];
                // BEGIN CONTACT POCKET STACK
                c.save();contactSafeInset();c.clip();
                for(const pocket of pockets) {
                    const [left,top,pocketWidth,bottom]=pocket;
                    // Clip the entire pocket/shadow/stroke/metal, not just
                    // the gold face. No paint can leak into another pocket
                    // or the surrounding chamfer/rim.
                    c.save();c.beginPath();
                    c.rect(left,top,pocketWidth,bottom-top);c.clip();
                    c.fillStyle="#08060d";c.fillRect(left,top,pocketWidth,bottom-top);
                    // A separately visible dark return on all sides. The
                    // broader pocket fits the intended ~4px metal rather
                    // than extending metal beyond the chamber. The
                    // shortened starts preserve the common trailing datum.
                    c.strokeStyle="#050309";c.lineWidth=.42;
                    c.strokeRect(left+.22,top+.22,pocketWidth-.44,bottom-top-.44);
                    // The special diagonal/drop contact is unchanged. Relax
                    // only the upper internal margin of regular pockets;
                    // keep the exact trailing margin/baseline.
                    const topMargin=bottom>17.16?.72:(left===14.72?.43:.48);
                    const x=left+.64,y=top+topMargin,padWidth=pocketWidth-1.28;
                    const height=bottom-y-.72;
                    c.save();c.beginPath();
                    c.rect(left+.48,top+topMargin-.18,pocketWidth-.96,bottom-top-topMargin+.18-.54);c.clip();
                    const metal=c.createLinearGradient(x+padWidth,y,x,y+height);
                    metal.addColorStop(0,"#d5bd82");metal.addColorStop(.28,"#a38450");
                    metal.addColorStop(.7,"#79603a");metal.addColorStop(1,"#51402a");
                    c.fillStyle=metal;c.fillRect(x,y,padWidth,height);
                    c.strokeStyle="#d3b579";c.lineWidth=.35;
                    c.beginPath();c.moveTo(x+.25,y+.3);c.lineTo(x+padWidth-.25,y+.3);
                    c.lineTo(x+padWidth-.25,y+height-.4);c.stroke();
                    c.restore(); // metal clip
                    c.restore(); // full pocket clip
                }
                c.restore(); // safe field clip
                // END CONTACT POCKET STACK
                // A shallow molded rear label recess, no imaginary data.
                c.strokeStyle="#503e5c";c.lineWidth=.65;c.strokeRect(12,31,39.5,32);

                // The rear right notch is the mirrored physical opening:
                // x=54.4 begins its inner wall, x=58 the exterior body.
                // Preserve a real open clearance between the two molded
                // shoulders instead of letting projected wall shadow fill it.
                c.save();
                c.globalCompositeOperation="destination-out";
                c.beginPath();c.moveTo(55.55,20.1);c.lineTo(63,20.1);
                c.lineTo(63,34.5);c.lineTo(55.55,34.5);c.closePath();
                c.fillStyle="#000000";c.fill();
                c.restore();
                // Subtle recessed wall; the left-facing cavity is dark.
                const socket=c.createLinearGradient(54.35,19.0,55.55,33.8);
                socket.addColorStop(0,"#382b40");socket.addColorStop(.22,"#100a16");
                socket.addColorStop(1,"#08050c");
                c.fillStyle=socket;c.fillRect(54.35,19.0,1.2,15.6);
                c.beginPath();c.moveTo(54.55,18.85);c.lineTo(57.7,18.85);
                c.lineTo(58.9,20.1);c.lineTo(55.55,20.1);c.closePath();
                c.fillStyle="#4d3e58";c.fill();
                c.beginPath();c.moveTo(55.55,34.5);c.lineTo(58.9,34.5);
                c.lineTo(57.6,35.45);c.lineTo(54.45,35.45);c.closePath();
                c.fillStyle="#24192e";c.fill();
                c.beginPath();c.moveTo(54.55,18.85);c.lineTo(57.7,18.85);
                c.strokeStyle="#73607f";c.lineWidth=.5;c.stroke();
                // Independent switch body protrudes from the inset wall.
                // Its tiny return ends with the switch, not with the shell.
                function rearSwitch() {
                    c.beginPath();c.moveTo(55.1,21.1);c.lineTo(56.1,20.4);
                    c.lineTo(57.95,21.2);c.lineTo(57.95,27.5);
                    c.lineTo(56.1,28.1);c.lineTo(55.1,27.8);c.closePath();
                }
                c.save();c.translate(.55,.65);rearSwitch();
                c.fillStyle="#3c1239";c.fill();c.restore();
                rearSwitch();
                const rearLight=c.createLinearGradient(58,20.3,55.1,28.4);
                rearLight.addColorStop(0,"#f77be8");rearLight.addColorStop(.35,"#bb238f");
                rearLight.addColorStop(1,"#350b2b");
                c.fillStyle=rearLight;c.fill();
                c.strokeStyle="#390e32";c.lineWidth=.45;c.stroke();
                c.beginPath();c.moveTo(56.15,20.85);c.lineTo(57.55,21.45);
                c.strokeStyle="#ef88e7";c.lineWidth=.35;c.stroke();
            }
        }
    }
    Image {
        objectName: "saveCardOriginalArtwork"
        visible: !card.rearFace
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
        visible: !card.rearFace && text.length > 0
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
