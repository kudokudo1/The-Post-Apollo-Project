import QtQuick
import "../components"
import "../services/tomograph/ActivityHistory.js" as History

// Event sequence instrument; no duration or CPU usage implied by mark spacing.
Item {
    id: root
    property var model: ({first:0,last:0,marks:[]})
    property double selectedSequence: 0
    signal eventRequested(double sequence)
    readonly property var lanes: History.filters().slice(1)
    readonly property var laneColors: [Colors.magenta,Colors.cyan,Colors.cyan,Colors.orange,Colors.yellow,Colors.cyan,Colors.white,Colors.yellow,Colors.magenta,Colors.cyan,Colors.cyan,Colors.yellow,Colors.magenta,Colors.cyan,Colors.magenta]
    readonly property real labelWidth: Math.min(80,width*0.30)
    readonly property real railWidth: Math.max(0,width-labelWidth-4)
    readonly property real laneHeight: Math.max(0,(height-38)/root.lanes.length)
    Canvas {
        id: rail
        x: root.labelWidth
        y: 16
        width: root.railWidth
        height: root.laneHeight*root.lanes.length
        onAvailableChanged: if(available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: root
            function onModelChanged() { rail.requestPaint() }
            function onSelectedSequenceChanged() { rail.requestPaint() }
        }
        onPaint: {
            const c=getContext("2d");
            c.reset(); c.clearRect(0,0,width,height);
            if(width<=0 || root.laneHeight<=0)return;
            const lh=root.laneHeight;
            for(let i=0;i<root.lanes.length;i++){
                c.fillStyle="#120c19";c.fillRect(0,i*lh+1,width,Math.max(0,lh-2));
                c.strokeStyle="#39283f";c.lineWidth=1;
                c.strokeRect(0.5,i*lh+1.5,Math.max(0,width-1),Math.max(0,lh-3));
            }
            c.strokeStyle="#39283f";
            for(let i=1;i<8;i++){
                c.beginPath();c.moveTo(width*i/8,0);c.lineTo(width*i/8,height);c.stroke();
            }
            const m=root.model, span=m.last-m.first+1;
            if(!m.first || span<=0)return;
            for(const mark of m.marks){
                const lane=root.lanes.indexOf(mark.lane);
                if(lane<0)continue;
                const x=(mark.sequence-m.first+0.5)/span*width;
                const y=lane*lh;
                c.fillStyle=root.laneColors[lane];
                const markWidth=Math.max(1,Math.min(3,width/span));
                if(mark.initial){
                    c.strokeStyle=c.fillStyle;
                    c.strokeRect(x-markWidth/2,y+Math.min(4,lh*0.2),markWidth,Math.max(1,lh*0.6));
                }else c.fillRect(x-markWidth/2,y+Math.min(4,lh*0.2),markWidth,Math.max(1,lh*0.6));
            }
            if(root.selectedSequence>=m.first && root.selectedSequence<=m.last){
                const x=(root.selectedSequence-m.first+0.5)/span*width;
                c.strokeStyle=Colors.yellow;c.lineWidth=1;
                c.beginPath();c.moveTo(x,0);c.lineTo(x,height);c.stroke();
            }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: function(mouse) {
                if(width<=0 || root.laneHeight<=0)return;
                const lane=root.lanes[Math.floor(mouse.y/root.laneHeight)];
                const n=History.timelinePick(root.model,lane,mouse.x/width,6/width);
                if(n>0)root.eventRequested(n);
            }
        }
    }
    Repeater {
        model: root.lanes
        delegate: GohuText {
            required property int index
            required property string modelData
            y: 16+index*root.laneHeight
            width: root.labelWidth
            height: root.laneHeight
            text: modelData
            color: root.laneColors[index]
            font.pixelSize: 10
            verticalAlignment: Text.AlignVCenter
        }
    }
    GohuText {
        width: parent.width
        text: "EVENT SEQUENCE // NOT ELAPSED TIME"
        color: Colors.white
        font.pixelSize: 10
        horizontalAlignment: Text.AlignHCenter
    }
    GohuText {
        x: root.labelWidth
        y: rail.y+rail.height+3
        width: root.railWidth/2
        text: root.model.first ? "#"+root.model.first : "--"
        color: Colors.white
        font.pixelSize: 10
    }
    GohuText {
        x: root.labelWidth+root.railWidth/2
        y: rail.y+rail.height+3
        width: root.railWidth/2
        horizontalAlignment: Text.AlignRight
        text: root.model.last ? "#"+root.model.last : "--"
        color: Colors.white
        font.pixelSize: 10
    }
}
