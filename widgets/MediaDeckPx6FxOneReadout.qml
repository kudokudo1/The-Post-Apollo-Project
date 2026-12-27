import QtQuick
import "../components"

Item {
    id: plate
    objectName: "mediaDeckPx6FxOneReadout"
    required property bool dryEnabled
    required property int presetIndex
    required property string preset
    required property int heldTrack
    required property var sends
    property bool liveAvailable:false
    property bool effectEnabled:false
    property bool effectActive:false
    property bool showReturn:false
    property int returnPercent:50
    readonly property bool sendPage: heldTrack>=0 && heldTrack<6
    readonly property int fontSmall: width<40?6:8
    readonly property string mark: effectActive ? "+" : "~"
    readonly property string roman: sendPage ? ["I","II","III","IV","V","VI"][heldTrack] : "I"
    Accessible.role: Accessible.Indicator
    Accessible.name: showReturn ? "FX I return "+returnPercent+" percent"+(liveAvailable?"":" dry preview")
        : sendPage ? "FX I "+(liveAvailable?"":"dry ")+"send track "+roman+" "+sends[heldTrack]+" percent"
        : "FX I reverb "+preset+", "+(liveAvailable ? (effectActive?"active":effectEnabled?"armed dry":"off") : "dry preview, no audio effect")
    clip: true
    Rectangle {
        id: header
        width: plate.sendPage ? Math.min(17,parent.width*.30) : parent.width
        height: Math.max(11,Math.min(16,parent.height*.21))
        anchors.right: parent.right
        color: Qt.alpha(Colors.cyan,.16)
        border.color: Colors.cyan
        Text {
            anchors.fill: parent; anchors.margins: 1
            text: plate.roman
            color: Colors.cyan
            font.family: "Noto Serif"
            font.bold: true
            font.pixelSize: Math.max(7,parent.height-2)
            fontSizeMode: Text.Fit
            minimumPixelSize: 5
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
    GohuText {
        visible: plate.sendPage
        x: 1
        text: "TR"
        color: Colors.cyan
        font.pixelSize: plate.fontSmall
    }
    GohuText {
        id: heading
        y: header.height+1
        width: parent.width
        text: plate.showReturn ? "RET "+plate.returnPercent+"%" : plate.sendPage ? "FX I  "+(plate.sends[plate.heldTrack]??0)+"%" : "REV  "+plate.mark
        color: Colors.white
        font.pixelSize: Math.max(7,Math.min(11,Math.floor(width/5)))
        elide: Text.ElideRight
    }
    Canvas {
        id: diagram
        objectName: "mediaDeckPx6FxOneDiagram"
        x: 2; y: heading.y+heading.implicitHeight+2
        width: Math.max(0,parent.width-4)
        height: Math.max(0,parent.height-y-footer.height-2)
        visible: height>=7
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: plate
            function onPresetIndexChanged() { diagram.requestPaint(); }
            function onHeldTrackChanged() { diagram.requestPaint(); }
            function onSendsChanged() { diagram.requestPaint(); }
            function onShowReturnChanged(){diagram.requestPaint();}
            function onReturnPercentChanged(){diagram.requestPaint();}
        }
        onPaint: {
            const ctx=getContext("2d");ctx.reset();
            const w=width,h=height;
            if(w<12||h<7)return;
            if(plate.showReturn){
                const bw=Math.max(6,w*.38),x=(w-bw)/2,bh=(h-2)*plate.returnPercent/100;
                ctx.fillStyle=Qt.alpha(Colors.cyan,.18);ctx.fillRect(x,1,bw,h-2);
                ctx.fillStyle=Colors.cyan;ctx.fillRect(x,h-1-bh,bw,bh);
            }else if(plate.sendPage) {
                const slot=w/6;
                for(let i=0;i<6;i++){
                    const x=slot*(i+.5),bw=Math.max(2,slot*.58);
                    ctx.fillStyle=Qt.alpha(Colors.cyan,.22);ctx.fillRect(x-bw/2,1,bw,h-2);
                    const bh=(h-2)*Math.max(0,Math.min(100,plate.sends[i]??0))/100;
                    ctx.fillStyle=i===plate.heldTrack?Colors.yellow:Colors.cyan;
                    ctx.fillRect(x-bw/2,h-1-bh,bw,bh);
                    if(i===plate.heldTrack){ctx.strokeStyle=Colors.white;ctx.strokeRect(x-bw/2-1,.5,bw+2,h-1);}
                }
            }else{
                // Illustrative preset envelope only, not a measured response.
                const count=12,slot=w/count;
                const factors=[.28,.65,.53,.39,.23];
                const decay=factors[Math.max(0,Math.min(4,plate.presetIndex))];
                for(let i=0;i<count;i++){
                    const bh=(h-2)*Math.exp(-i*decay);
                    ctx.fillStyle=Qt.alpha(Colors.cyan,.18);
                    for(let y=1;y<h;y+=3)ctx.fillRect(i*slot,y,Math.max(1,slot-1),1);
                    ctx.fillStyle=Colors.cyan;
                    ctx.fillRect(i*slot,h-1-bh,Math.max(1,slot-1),bh);
                }
            }
        }
    }
    GohuText {
        id: footer
        anchors.bottom: parent.bottom
        width: parent.width
        text: plate.showReturn ? (plate.liveAvailable?"RETURN":"RET DRY") : plate.sendPage ? (plate.liveAvailable?"SEND":"SEND DRY")
            : plate.preset+(!plate.liveAvailable?" DRY":plate.effectActive?" LIVE":plate.effectEnabled?" ARM":" OFF")
        horizontalAlignment: Text.AlignHCenter
        color: Qt.alpha(Colors.cyan,.85)
        font.pixelSize: plate.fontSmall
        elide: Text.ElideRight
    }
}
