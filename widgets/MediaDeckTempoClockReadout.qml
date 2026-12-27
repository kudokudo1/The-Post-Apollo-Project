import QtQuick
import "../components"

Item {
    id:plate
    objectName:"mediaDeckTempoClockReadout"
    required property string choice
    required property string source
    required property bool midiOutAvailable
    readonly property bool choiceAvailable:choice==="INT"&&source==="INT"
    readonly property int tiny:width<42?6:8
    Accessible.role:Accessible.Indicator
    Accessible.name:"Actual clock source "+source+", "+(choiceAvailable?"internal":choice+" unavailable")+", MIDI output unavailable"
    GohuText {
        x:1;y:0;width:parent.width
        text:"SRC "+plate.source
        color:Colors.cyan
        font.pixelSize:plate.tiny+1
        elide:Text.ElideRight
    }
    GohuText {
        objectName:"mediaDeckTempoClockChoice"
        y:plate.tiny+3
        width:parent.width
        text:plate.choiceAvailable?"INTERNAL":plate.choice+" N/A"
        color:plate.choiceAvailable?Colors.white:Colors.yellow
        font.pixelSize:plate.tiny
        horizontalAlignment:Text.AlignHCenter
        elide:Text.ElideRight
    }
    Canvas {
        anchors.horizontalCenter:parent.horizontalCenter
        y:plate.tiny*2+7
        width:Math.max(8,parent.width-6)
        height:Math.max(4,parent.height-y-status.height-4)
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onPaint:{
            const ctx=getContext("2d");ctx.reset();
            const w=width,h=height;
            ctx.strokeStyle=Colors.cyan;ctx.lineWidth=1;
            ctx.beginPath();ctx.moveTo(0,h*.75);
            const step=w/8;
            for(let i=0;i<8;i++) {
                const y=i%2?h*.25:h*.75;
                ctx.lineTo(i*step,y);ctx.lineTo((i+1)*step,y);
            }
            ctx.stroke();
        }
    }
    GohuText {
        id:status
        objectName:"mediaDeckTempoClockOutput"
        anchors.bottom:parent.bottom
        width:parent.width
        text:plate.midiOutAvailable?"OUT ~":"OUT ~ N/A"
        color:Qt.alpha(Colors.white,.75)
        font.pixelSize:plate.tiny
        horizontalAlignment:Text.AlignHCenter
        elide:Text.ElideRight
    }
}
