import QtQuick
import "../components"
import "../components/MediaDeckCelestialStar.js" as Star

// One physical input. Roman I refers to the sole input, not the six source strips.
Item {
    id: plate
    objectName: "mediaDeckPx6InputReadout"
    required property int selection
    required property string mode
    required property string status
    property bool balanceMode: false
    property var balance: null
    readonly property bool balanceReady: typeof balance==="number" && Number.isFinite(balance) && balance>=-1 && balance<=1
    readonly property string balanceLabel: !balanceReady ? "—" : Math.abs(balance)<.005 ? "CENTER"
        : (balance<0?"TIP ":"RING ")+Math.round(Math.abs(balance)*100)+"%"
    Accessible.role: Accessible.StaticText
    Accessible.name: "Patch In I, " + mode + ", " + status + (balanceMode?", balance "+balanceLabel:"")
    GohuText {
        text: "PATCH IN"
        color: Colors.white
        width: parent.width * 0.72
        font.pixelSize: 7
        elide: Text.ElideRight
    }
    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 1
        width: Math.max(11, Math.min(17, parent.width * 0.27))
        height: width
        color: "transparent"
        border.color: Colors.cyan
        Text {
            anchors.fill: parent
            text: "I"
            font.family: "Noto Serif"
            font.bold: true
            font.pixelSize: parent.height - 2
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: Colors.white
        }
    }
    Canvas {
        id: diagram
        objectName: "mediaDeckPx6InputDiagram"
        y: Math.min(20, plate.height * 0.28)
        width: parent.width
        height: Math.max(8, Math.min(23, parent.height - y - 20))
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: plate
            function onSelectionChanged() { diagram.requestPaint(); }
            function onBalanceModeChanged(){diagram.requestPaint();}
            function onBalanceChanged(){diagram.requestPaint();}
        }
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const cy = height / 2, slot = width / 3;
            if(plate.balanceMode){
                const w=Math.max(2,width-8),h=Math.max(3,height*.25),x=4;
                ctx.strokeStyle=Qt.alpha(Colors.cyan,.6);ctx.strokeRect(x,cy-h/2,w,h);
                if(plate.balanceReady){
                    const left=(1-plate.balance)/2;
                    ctx.fillStyle=Colors.yellow;ctx.fillRect(x,cy-h/2,w*left,h);
                    ctx.fillStyle=Colors.cyan;ctx.fillRect(x+w*left,cy-h/2,w*(1-left),h);
                }
                ctx.strokeStyle=Colors.white;ctx.beginPath();ctx.moveTo(x+w/2,cy-h);ctx.lineTo(x+w/2,cy+h);ctx.stroke();
                return;
            }
            const r = Math.min(slot * 0.22, height * 0.32);
            for (let i = 0; i < 3; ++i) {
                const cx = slot * (i + .5);
                const ink = i === plate.selection ? Colors.yellow
                    : i === 1 ? Colors.white : Qt.alpha(Colors.white, .35);
                if (i === 1) {
                    ctx.strokeStyle = ink;
                    ctx.lineWidth = 1;
                    for (const d of [-r * .45, r * .45]) {
                        ctx.beginPath(); ctx.arc(cx + d, cy, r, 0, 2 * Math.PI); ctx.stroke();
                    }
                } else if (i === 0) Star.fill(ctx, cx, cy, r, ink);
                else for (const d of [-r, r]) Star.fill(ctx, cx + d, cy, r * .65, ink);
            }
        }
    }
    GohuText {
        y: diagram.y + diagram.height
        width: parent.width
        text: plate.balanceMode ? plate.balanceLabel : plate.mode
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: parent.width < 42 ? 7 : 8
        color: Colors.yellow
        elide: Text.ElideRight
    }
    GohuText {
        anchors.bottom: parent.bottom
        width: parent.width
        text: plate.status
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: parent.width < 48 ? 6 : 7
        color: plate.status === "LINKED" ? Colors.green : Colors.white
        elide: Text.ElideRight
    }
}
