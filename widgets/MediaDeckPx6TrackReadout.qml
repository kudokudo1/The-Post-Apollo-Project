import QtQuick
import "../components"

// Schematic track parameters: confirmed native readback where admitted, dry otherwise.
Item {
    id: plate
    objectName: "mediaDeckPx6TrackReadout"
    required property var selection
    property bool live: false
    readonly property int fontSmall: width<40?6:8
    readonly property string mode: selection?.page??""
    readonly property string heading: ({filter:"FLT",compressor:"COMP",gain:"GAIN",pan:"PAN"})[mode]??""
    readonly property real headerHeight: Math.max(12,Math.min(17,height*.21))
    clip: true
    Accessible.role: Accessible.Indicator
    Accessible.name: selection ? selection.label+" track "+selection.track+" "+heading+" "+selection.pretty+(live?" confirmed native "+(mode==="gain"?"software trim":mode==="pan"?"stereo balance":"filter"):" dry preset only") : ""
    GohuText {
        text: plate.heading
        x: 0; y: 1
        width: Math.max(0,plate.width-track.width-1)
        color: Colors.cyan
        font.pixelSize: plate.fontSmall
        elide: Text.ElideRight
    }
    Rectangle {
        id: track
        anchors.right: parent.right
        width: plate.headerHeight; height: width
        border.color: Colors.cyan
        color: "transparent"
        Text {
            objectName: "mediaDeckPx6TrackNumeral"
            anchors.fill: parent; anchors.margins: 1
            text: plate.selection?.track??""
            color: Colors.cyan
            font.family: "Noto Serif"
            font.bold: true
            font.pixelSize: parent.height-2
            minimumPixelSize: 5
            fontSizeMode: Text.Fit
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
    GohuText {
        y: plate.fontSmall+2
        width: Math.max(0,plate.width-track.width-1)
        text: plate.selection?.label??""
        color: Colors.white
        font.pixelSize: Math.max(6,plate.fontSmall-1)
        elide: Text.ElideRight
    }
    GohuText {
        id: value
        objectName: "mediaDeckPx6TrackValue"
        y: plate.headerHeight+2
        width: parent.width
        height: Math.max(10,Math.min(17,plate.height*.22))
        text: plate.selection?.pretty??""
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: Colors.white
        font.pixelSize: Math.max(7,Math.min(12,Math.floor(width/5.2)))
        elide: Text.ElideRight
    }
    Canvas {
        id: graph
        objectName: "mediaDeckPx6TrackDiagram"
        x: 2; y: value.y+value.height+2
        width: Math.max(0,parent.width-4)
        height: Math.max(0,parent.height-y-footer.height-2)
        visible: height>=7 && !!plate.selection
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections { target: plate; function onSelectionChanged() { graph.requestPaint(); } }
        onPaint: {
            const ctx=getContext("2d");
            ctx.reset();
            const s=plate.selection,w=width,h=height;
            if(!s||w<8||h<7)return;
            ctx.lineWidth=1;
            ctx.strokeStyle=Colors.cyan;
            ctx.fillStyle=Colors.white;
            if(s.page==="gain"||s.page==="compressor"){
                const cx=w/2,cy=h*.60,r=Math.min(w*.28,h*.42);
                const alpha=s.page==="gain"?(s.value+18)/36:s.value/100;
                for(let i=0;i<=10;i++){
                    const th=(-145+290*i/10)*Math.PI/180;
                    ctx.beginPath();
                    ctx.moveTo(cx+Math.sin(th)*r,cy-Math.cos(th)*r);
                    ctx.lineTo(cx+Math.sin(th)*(r+2),cy-Math.cos(th)*(r+2));
                    ctx.stroke();
                }
                const th=(-145+290*alpha)*Math.PI/180;
                ctx.beginPath();
                ctx.arc(cx,cy,r*.55,0,2*Math.PI);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(cx,cy);
                ctx.lineTo(cx+Math.sin(th)*r*.8,cy-Math.cos(th)*r*.8);
                ctx.strokeStyle=Colors.white;ctx.stroke();
            } else if(s.page==="pan"){
                for(let i=0;i<=10;i++){
                    const x=1+(w-2)*i/10;
                    ctx.fillStyle=i===5?Colors.white:Qt.alpha(Colors.cyan,.6);
                    ctx.fillRect(x,i===5?h*.1:h*.25,1,i===5?h*.6:h*.3);
                }
                const x=1+(w-2)*s.value/100;
                ctx.fillStyle=Colors.yellow;
                ctx.fillRect(Math.max(0,x-1),0,2,h*.9);
            } else if(s.page==="filter"){
                ctx.strokeStyle=Qt.alpha(Colors.cyan,.25);
                ctx.beginPath();
                for(const x of [0,w/2,w]){ctx.moveTo(x,0);ctx.lineTo(x,h);}
                for(const y of [1,h*.5,h-1]){ctx.moveTo(0,y);ctx.lineTo(w,y);}
                ctx.stroke();
                const x=s.cutoff ? Math.max(2,Math.min(w-2,Math.log(s.cutoff/20)/Math.log(1000)*w)):w/2;
                ctx.strokeStyle=Colors.white;
                ctx.beginPath();
                if(s.filter==="HP"){ctx.moveTo(0,h-1);ctx.lineTo(x,1);ctx.lineTo(w,1);}
                else if(s.filter==="LP"){ctx.moveTo(0,1);ctx.lineTo(x,1);ctx.lineTo(w,h-1);}
                else {ctx.moveTo(0,1);ctx.lineTo(w,1);}
                ctx.stroke();
            }
        }
    }
    GohuText {
        id: footer
        anchors.bottom: parent.bottom
        width: parent.width
        text: plate.mode==="filter" ? (plate.selection?.filter??"OFF")+" / "+(plate.live?"LIVE":"DRY")
            : plate.mode==="pan" ? (plate.live?"BAL / LIVE":"L C R / DRY") : plate.live?"LIVE":"DRY"
        horizontalAlignment: Text.AlignHCenter
        color: Qt.alpha(Colors.cyan,.8)
        font.pixelSize: plate.fontSmall
        elide: Text.ElideRight
    }
}
