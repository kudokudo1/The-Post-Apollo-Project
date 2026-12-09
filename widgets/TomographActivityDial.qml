import QtQuick
import "../components"

// Passive physical buffer face. The owner supplies count and write sequence.
// 64 visible groups, each representing four of the 256 physical slots.
Item {
    id: root
    property int count: 0
    property int matchingCount: count
    property var matchingGroups: null
    property string filterLabel: "ALL"
    property double sequence: 0
    property double selectedSequence: 0
    signal slotGroupRequested(int group)
    readonly property int nextSlot: sequence % 256
    readonly property real diameter: Math.max(0, Math.min(width,height)-20)
    InstrumentChassis {
        anchors.centerIn: parent
        faceDiameter: root.diameter
        clearance: 10
        structuralColor: Colors.cyan
    }
    Canvas {
        id: face
        anchors.centerIn: parent
        width: root.diameter
        height: width
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        Connections {
            target: root
            function onMatchingGroupsChanged() { if (face.visible) face.requestPaint() }
            function onCountChanged() { if (face.visible) face.requestPaint() }
            function onSequenceChanged() { if (face.visible) face.requestPaint() }
            function onSelectedSequenceChanged() { if (face.visible) face.requestPaint() }
        }
        onPaint: {
            const c = getContext("2d"), tau = 2*Math.PI;
            c.reset(); c.clearRect(0,0,width,height);
            if (width <= 0) return;
            c.translate(width/2,height/2); c.scale(width/216,width/216);
            function ring(r,fill,stroke,line) {
                c.beginPath(); c.arc(0,0,r,0,tau);
                if(fill){c.fillStyle=fill;c.fill();}
                c.strokeStyle=stroke;c.lineWidth=line;c.stroke();
            }
            ring(107,"#09060e","#78858a",1);
            ring(102,null,Colors.cyan,1);
            ring(67,"#120c19",Colors.magenta,2);
            ring(62,null,"#39283f",1);
            for(let i=0;i<64;i++){
                c.save(); c.rotate(i*tau/64);
                c.fillStyle=i%8===0?Colors.white:"#78858a";
                c.fillRect(-0.7,-99,1.4,i%8===0?7:3);
                const occupied=Math.max(0,Math.min(4,root.count-i*4));
                c.fillStyle="#39283f"; c.fillRect(-3.3,-88,6.6,17);
                if(occupied){
                    c.fillStyle=root.filterLabel==="ALL"?Colors.cyan:"#425456";
                    c.fillRect(-3.3,-71-17*occupied/4,6.6,17*occupied/4);
                    const matching=root.matchingGroups ? root.matchingGroups[i] : occupied;
                    if(matching){
                        c.fillStyle=Colors.cyan;
                        c.fillRect(-3.3,-71-17*matching/4,6.6,17*matching/4);
                    }
                }
                if(root.selectedSequence>0 && Math.floor(((root.selectedSequence-1)%256)/4)===i){
                    c.strokeStyle=Colors.yellow;c.lineWidth=1.5;c.strokeRect(-4,-89,8,19);
                }
                c.restore();
            }
            c.save();c.rotate(root.nextSlot*tau/256);
            c.fillStyle=Colors.orange;
            c.beginPath();c.moveTo(-4,-106);c.lineTo(4,-106);c.lineTo(0,-91);c.closePath();c.fill();
            c.fillRect(-1.5,-69,3,7);c.restore();
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: function(mouse) {
                const dx=mouse.x-width/2,dy=mouse.y-height/2;
                const radius=Math.hypot(dx,dy)/(width/216);
                if(radius<69||radius>106)return;
                const turn=(Math.atan2(dx,-dy)/(2*Math.PI)+1)%1;
                root.slotGroupRequested(Math.floor(turn*64+0.5)%64);
            }
        }
    }
    Column {
        anchors.centerIn: face
        width: face.width*0.55
        spacing: 1
        GohuText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.filterLabel==="ALL" ? "ACTIVITY" : root.filterLabel
            color: Colors.magenta
            font.pixelSize: Math.max(8,root.diameter*0.055)
        }
        GohuText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: String(root.matchingCount).padStart(3,"0")
            color: Colors.cyan
            font.pixelSize: Math.max(14,root.diameter*0.22)
        }
        Rectangle { width: parent.width; height: 1; color: Colors.magenta }
        GohuText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.filterLabel==="ALL" ? "/ 256" : "/ " + root.count + " STORED"
            color: Colors.white
            font.pixelSize: Math.max(9,root.diameter*0.07)
        }
        GohuText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "NEXT SLOT"
            color: Colors.orange
            font.pixelSize: Math.max(8,root.diameter*0.05)
        }
    }
}
