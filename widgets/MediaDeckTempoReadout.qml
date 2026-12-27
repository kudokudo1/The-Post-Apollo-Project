import QtQuick
import "../components"

Item {
    id:plate
    objectName:"mediaDeckTempoReadout"
    required property var tempoOwner
    property var timing: ({bpm:120,running:false,beat:0,phase:0,pulse:false})
    function refresh() { if(tempoOwner)timing=tempoOwner.snapshot(); }
    onVisibleChanged: if(visible)refresh()
    onTempoOwnerChanged: if(visible)refresh()
    Connections {
        target:plate.tempoOwner
        function onClockStateChanged(){if(plate.visible)plate.refresh();}
    }
    Timer {
        // Sample only visible running art. The owner independently computes
        // real phase from the native monotonic elapsed clock.
        interval:32
        repeat:true
        running:plate.visible&&plate.tempoOwner?.running===true
        onTriggered:plate.refresh()
    }
    Accessible.role:Accessible.Indicator
    Accessible.name:"Internal tempo "+(tempoOwner?.bpm??120)+" BPM, "+(tempoOwner?.running?"running":"stopped")
    MediaTransportGlyph {
        x:1;y:0
        width:13;height:12
        symbol:plate.timing.running?"play":"pause"
        ink:plate.timing.running?Colors.omnitrix:Colors.white
    }
    Rectangle {
        objectName:"mediaDeckTempoBeatPulse"
        anchors.right:parent.right
        anchors.rightMargin:3
        y:3;width:5;height:5;radius:width/2
        color:plate.timing.pulse?Colors.cyan:Qt.alpha(Colors.cyan,.18)
    }
    Canvas {
        id:metronome
        objectName:"mediaDeckTempoMetronome"
        anchors.horizontalCenter:parent.horizontalCenter
        y:13
        width:Math.min(36,parent.width-4)
        height:Math.max(9,parent.height-13-bpmReadout.height-label.height-3)
        readonly property real armAngle:plate.timing.running
            ? Math.cos((plate.timing.beat+plate.timing.phase)*Math.PI)*25 : 0
        onArmAngleChanged:requestPaint()
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onVisibleChanged:if(visible)requestPaint()
        onPaint:{
            const ctx=getContext("2d");ctx.reset();
            const w=width,h=height,c=w/2;
            if(w<6||h<6)return;
            ctx.beginPath();
            ctx.moveTo(c-2,2);ctx.lineTo(c+2,2);
            ctx.lineTo(w*.83,h-1);ctx.lineTo(w*.17,h-1);ctx.closePath();
            ctx.fillStyle=Qt.alpha(Colors.cyan,.16);ctx.fill();
            ctx.strokeStyle=Colors.cyan;ctx.lineWidth=1;ctx.stroke();
            ctx.save();
            ctx.translate(c,h*.82);ctx.rotate(armAngle*Math.PI/180);
            ctx.strokeStyle=Colors.white;ctx.lineWidth=1.1;
            ctx.beginPath();ctx.moveTo(0,0);ctx.lineTo(0,-h*.70);ctx.stroke();
            ctx.fillStyle=Colors.white;
            ctx.fillRect(-2,-h*.44,4,4);
            ctx.restore();
        }
    }
    GohuText {
        id:bpmReadout
        objectName:"mediaDeckTempoValue"
        anchors.bottom:label.top
        width:parent.width
        height:Math.max(12,Math.min(18,parent.height*.24))
        text:String(plate.tempoOwner?.bpm??120)
        color:Colors.white
        font.pixelSize:Math.max(8,Math.min(14,Math.floor(width/3.5)))
        horizontalAlignment:Text.AlignHCenter
        verticalAlignment:Text.AlignVCenter
    }
    GohuText {
        id:label
        anchors.bottom:parent.bottom
        width:parent.width
        height:Math.max(9,Math.min(13,parent.height*.17))
        text:"BPM"
        color:Colors.cyan
        horizontalAlignment:Text.AlignHCenter
        font.pixelSize:8
    }
}
