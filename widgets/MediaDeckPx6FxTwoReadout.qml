import QtQuick
import "../components"

// FX II actual readback where admitted, explicit dry previews otherwise.
// The diagrams depict parameters, not a measured signal. One insert target.
Item {
    id:plate
    objectName: "mediaDeckPx6FxTwoReadout"
    required property bool dryEnabled
    required property var selection
    required property int targetTrack
    readonly property string mode: selection?.mode??"filter"
    readonly property string targetText: targetTrack===-2?"PATCH":targetTrack<0?"MAIN":["I","II","III","IV","V","VI"][targetTrack]
    property bool liveAvailable:false
    property bool actualEnabled:false
    property bool actualActive:false
    property bool switching:false
    readonly property string status: switching ? "WAIT" : !liveAvailable ? (dryEnabled?"DRY*":"DRY") : actualActive ? "LIVE" : actualEnabled ? "ARM" : "OFF"
    readonly property string mark: actualActive?"+":"~"
    readonly property int cutoff:selection?.cutoff??50
    readonly property real cutoffHz:cutoff<50?40*Math.pow(20000/40,cutoff/49):cutoff>50?20*Math.pow(20000/20,(cutoff-51)/48):0
    readonly property string filterKind:cutoff<50?"LP":cutoff>50?"HP":"BYP"
    readonly property real tremoloHz:.5+11.5*Math.pow((selection?.tremolo??50)/99,2)
    readonly property string code: ({filter:"FLT",crusher:"CRU",distortion:"DST",tremolo:"TRM",freeze:"FRZ"})[mode]??"FLT"
    readonly property int tiny: width<40?6:8
    clip:true
    Accessible.role: Accessible.Indicator
    Accessible.name: "FX II "+mode+", "+targetText+", "+(liveAvailable ? status+
        (mode==="filter"?", "+filterKind+(cutoffHz?", "+Math.round(cutoffHz)+" Hz":""):mode==="tremolo"?", "+tremoloHz.toFixed(1)+" Hz, 80 percent depth":", hard clip "+selection?.preset)
        : "dry preview "+(dryEnabled?"enabled":"off")+", no audio effect")
    Rectangle {
        id:header
        width:parent.width
        height:Math.max(12,Math.min(16,parent.height*.21))
        color:Qt.alpha(Colors.cyan,.16)
        border.color:Colors.cyan
        Text {
            x:1
            width:parent.width*.48
            height:parent.height
            text:"II"
            color:Colors.cyan
            font.family:"Noto Serif"
            font.bold:true
            font.pixelSize:parent.height-2
            fontSizeMode:Text.Fit
            minimumPixelSize:5
            horizontalAlignment:Text.AlignHCenter
            verticalAlignment:Text.AlignVCenter
        }
        Text {
            objectName:"mediaDeckPx6FxTwoTarget"
            anchors.right:parent.right
            anchors.rightMargin:2
            anchors.verticalCenter:parent.verticalCenter
            width:parent.width*.53
            height:parent.height-2
            text:plate.targetText
            color:Colors.white
            font.family:plate.targetTrack<0?"GohuFont 11 Nerd Font Mono":"Noto Serif"
            font.bold:plate.targetTrack>=0
            font.pixelSize:plate.targetTrack<0?plate.tiny:parent.height-4
            minimumPixelSize:5
            fontSizeMode:Text.Fit
            horizontalAlignment:Text.AlignRight
            verticalAlignment:Text.AlignVCenter
            elide:Text.ElideRight
        }
    }
    GohuText {
        id:heading
        objectName:"mediaDeckPx6FxTwoHeading"
        y:header.height+1
        width:parent.width
        text:plate.code+"  "+plate.mark
        color:Colors.white
        font.pixelSize:Math.max(7,Math.min(11,Math.floor(width/5)))
        elide:Text.ElideRight
    }
    Item {
        id:filterPanel
        objectName:"mediaDeckPx6FxTwoFilterParameters"
        visible:plate.mode==="filter"
        y:heading.y+heading.implicitHeight+1
        width:parent.width
        height:Math.max(0,parent.height-y-footer.height-1)
        Repeater {
            model:["cutoff","resonance"]
            Item {
                id:knob
                required property string modelData
                required property int index
                readonly property real value:plate.selection?.[modelData]??0
                readonly property bool chosen:plate.selection?.parameter===modelData
                x:index*width
                width:filterPanel.width/2
                height:filterPanel.height
                GohuText {
                    width:parent.width
                    text:knob.index===0?"CUT":"RES"
                    color:knob.chosen?Colors.yellow:Colors.cyan
                    font.pixelSize:plate.tiny
                    horizontalAlignment:Text.AlignHCenter
                }
                Rectangle {
                    id:round
                    width:Math.max(5,Math.min(16,parent.width-5,parent.height-plate.tiny*2-3))
                    height:width
                    anchors.centerIn:parent
                    color:"transparent"
                    border.color:knob.chosen?Colors.yellow:Colors.cyan
                    radius:width/2
                    Item {
                        anchors.fill:parent
                        rotation:-135+knob.value/99*270
                        Rectangle {
                            anchors.horizontalCenter:parent.horizontalCenter
                            y:1; width:1; height:Math.max(2,parent.height*.33)
                            color:knob.chosen?Colors.yellow:Colors.white
                        }
                    }
                }
                GohuText {
                    objectName:knob.index===0?"mediaDeckPx6FxTwoCutoff":"mediaDeckPx6FxTwoResonance"
                    anchors.bottom:parent.bottom
                    width:parent.width
                    text:String(knob.value)
                    font.pixelSize:plate.tiny
                    color:knob.chosen?Colors.yellow:Colors.white
                    horizontalAlignment:Text.AlignHCenter
                }
            }
        }
    }
    Canvas {
        id:diagram
        objectName:"mediaDeckPx6FxTwoDiagram"
        x:2; y:heading.y+heading.implicitHeight+2
        width:Math.max(0,parent.width-4)
        height:Math.max(0,parent.height-y-footer.height-2)
        visible:plate.mode!=="filter"&&height>=7
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onVisibleChanged:if(visible)requestPaint()
        Connections {
            target:plate
            function onSelectionChanged(){diagram.requestPaint();}
        }
        onPaint:{
            const ctx=getContext("2d");ctx.reset();
            const w=width,h=height,s=plate.selection;
            if(!s||w<10||h<7)return;
            ctx.strokeStyle=Qt.alpha(Colors.cyan,.25);
            ctx.lineWidth=.6;
            for(let y=1;y<h;y+=4){ctx.beginPath();ctx.moveTo(0,y);ctx.lineTo(w,y);ctx.stroke();}
            ctx.strokeStyle=Colors.cyan;ctx.lineWidth=1;
            if(plate.mode==="freeze"){
                // Repeated schematic rows, never a captured signal.
                const top=1, bottom=Math.max(4,h*.67),span=bottom-top;
                ctx.strokeStyle=Qt.alpha(Colors.cyan,.55);
                for(let row=0;row<4;row++){
                    const y=top+span*row/3;
                    ctx.beginPath();ctx.moveTo(0,y);ctx.lineTo(w,y);ctx.stroke();
                }
                for(let col=0;col<=8;col++){
                    const x=w*col/8;
                    ctx.beginPath();ctx.moveTo(w*.25+x*.5,top);ctx.lineTo(x,bottom);ctx.stroke();
                }
                ctx.strokeStyle=Colors.cyan;
                ctx.beginPath();
                for(let x=0;x<w;x++){
                    const y=top+span*.4+Math.sin(x/w*Math.PI*8)*span*.22;
                    if(x===0)ctx.moveTo(x,y);else ctx.lineTo(x,y);
                }
                ctx.stroke();
                const y=h-2,start=5,end=w-5;
                if(end>start){
                    ctx.fillStyle=Qt.alpha(Colors.cyan,.7);
                    for(let x=start;x<=end;x+=3)ctx.fillRect(x,y,1,1);
                    ctx.fillStyle=Colors.cyan;ctx.fillRect(w/2,y-2,1,5);
                    const x=start+(end-start)*(s.freeze+50)/100;
                    ctx.fillStyle=Colors.yellow;ctx.fillRect(x-1,y-2,2,5);
                }
            }else if(plate.mode==="tremolo"){
                const cycles=2+Math.round(s.tremolo/99*7);
                ctx.beginPath();
                for(let px=0;px<w;px++){
                    const py=h/2+Math.sin(px/w*Math.PI*2*cycles)*h*.38;
                    if(px===0)ctx.moveTo(px,py);else ctx.lineTo(px,py);
                }
                ctx.stroke();
            }else if(plate.mode==="crusher"){
                const step=3+s.presetIndex*2;
                ctx.beginPath();
                let last=h*.5;
                for(let i=0;i<w;i+=step){
                    const y=Math.round((h/2+Math.sin(i/w*6.28)*h*.38)/2)*2;
                    ctx.moveTo(i,last);ctx.lineTo(i,y);ctx.lineTo(Math.min(w,i+step),y);last=y;
                }
                ctx.stroke();
            }else{
                const gain=1.4+s.presetIndex*.75;
                ctx.beginPath();
                for(let px=0;px<w;px++){
                    const raw=Math.sin(px/w*6.28)*gain;
                    const py=h/2+Math.max(-1,Math.min(1,raw))*h*.42;
                    if(px===0)ctx.moveTo(px,py);else ctx.lineTo(px,py);
                }
                ctx.stroke();
            }
        }
    }
    GohuText {
        visible:plate.mode==="freeze"
        x:0; y:diagram.y+diagram.height-height
        text:"−"
        color:Colors.white
        font.pixelSize:plate.tiny
    }
    GohuText {
        visible:plate.mode==="freeze"
        anchors.right:parent.right
        y:diagram.y+diagram.height-height
        text:"+"
        color:Colors.white
        font.pixelSize:plate.tiny
    }
    GohuText {
        id:footer
        objectName:"mediaDeckPx6FxTwoFooter"
        anchors.bottom:parent.bottom
        width:parent.width
        text:plate.mode==="filter"?(plate.liveAvailable?plate.filterKind+" "+plate.status:plate.status)
            :plate.mode==="tremolo"?(plate.liveAvailable?plate.tremoloHz.toFixed(1)+"Hz "+plate.status:String(plate.selection?.tremolo??0)+" "+plate.status)
            :plate.mode==="freeze"?((plate.selection?.freeze??0)>0?"+":"")+String(plate.selection?.freeze??0)+" "+plate.status
            :(plate.selection?.preset??"")+" "+plate.status
        horizontalAlignment:Text.AlignHCenter
        color:Qt.alpha(Colors.cyan,.87)
        font.pixelSize:plate.tiny
        elide:Text.ElideRight
    }
}
