import QtQuick
import "../components"
import "MediaDeckPx6EqPreview.js" as Preset

// TX-6-inspired brief readout of the three-band knobs.
// The diagram depicts band settings, not measured frequency response.
// LIVE is an exact confirmed owner setting; DRY remains a local preview.
Item {
    id: page
    objectName: "mediaDeckPx6EqReadout"
    property var selection: null
    property bool live: false
    readonly property bool compact: width < 42
    readonly property int miniSize: width < 34 ? 6 : 8
    readonly property real trackHeight: Math.max(9,Math.min(16,Math.round(height*.20)))
    readonly property real bandHeight: Math.max(7,Math.min(11,Math.round(height*.14)))
    readonly property real valueHeight: Math.max(9,Math.min(17,Math.round(height*.21)))
    readonly property real footerHeight: Math.max(7,Math.min(11,Math.round(height*.14)))
    clip: true
    Accessible.role: Accessible.Indicator
    Accessible.name: selection ? "Track "+selection.track+" "+selection.label+" "
        +selection.band.toUpperCase()+" "+selection.valueText+(live?" / confirmed EQ": " / EQ preset only, audio unchanged") : ""
    Row {
        id: bandHeader
        y: 1
        spacing: page.compact ? 0 : 2
        Repeater {
            model: ["high","mid","low"]
            GohuText {
                required property string modelData
                objectName: "mediaDeckPx6EqBand_" + modelData
                text: modelData[0].toUpperCase()
                color: page.selection?.band===modelData ? Colors.white : Qt.alpha(Colors.cyan,.56)
                font.pixelSize: page.miniSize
            }
        }
    }
    Rectangle {
        id: trackBox
        objectName: "mediaDeckPx6EqTrackBox"
        anchors.right: parent.right
        y: 0
        width: page.trackHeight; height: width
        color: "transparent"
        border.color: Qt.alpha(Colors.cyan,.74)
        Text {
            objectName: "mediaDeckPx6EqTrack"
            anchors.fill: parent; anchors.margins: 1
            text: page.selection ? ["I","II","III","IV","V","VI"][page.selection.track-1] : ""
            color: Colors.cyan
            // Serifs make I clear even in the smallest track square.
            font.family: "Noto Serif"
            font.bold: true
            font.pixelSize: Math.max(7,page.trackHeight-2)
            fontSizeMode: Text.Fit
            minimumPixelSize: 5
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
    Item {
        id: indicator
        objectName: "mediaDeckPx6EqRotary"
        width: Math.max(6,Math.min(10,page.bandHeight))
        height: width
        readonly property bool fitsHeader: bandHeader.width+2+width <= trackBox.x-1
        x: fitsHeader ? bandHeader.width+2 : 0
        y: fitsHeader ? 1 : page.trackHeight
        Rectangle {
            anchors.fill:parent
            radius:width/2
            color:"transparent"
            border.color:Colors.cyan
        }
        Item {
            objectName:"mediaDeckPx6EqRotaryIndex"
            anchors.fill:parent
            rotation:page.selection?.angle ?? 0
            Rectangle {
                anchors.horizontalCenter:parent.horizontalCenter
                y:1; width:1; height:Math.max(2,parent.height*.35)
                color:Colors.white
            }
        }
    }
    GohuText {
        objectName: "mediaDeckPx6EqActiveBand"
        x: indicator.fitsHeader ? 0 : indicator.width+2
        y: page.trackHeight
        width: parent.width-x
        text: page.selection ? (page.compact ? page.selection.band[0].toUpperCase()
            : page.selection.band.toUpperCase()+" "+page.selection.label) : ""
        color: Colors.cyan
        font.pixelSize: page.miniSize
        elide: Text.ElideRight
    }
    GohuText {
        objectName: "mediaDeckPx6EqValue"
        x: 0
        y: page.trackHeight+page.bandHeight
        width: parent.width
        height: page.valueHeight
        text: page.selection?.valueText ?? ""
        color: Colors.white
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: Math.min(14,Math.max(6,Math.floor(width/4.8)))
        elide: Text.ElideRight
    }
    Canvas {
        id: graph
        objectName: "mediaDeckPx6EqPresetGraph"
        x: 1
        y: page.trackHeight+page.bandHeight+page.valueHeight+1
        width: Math.max(0,parent.width-2)
        height: Math.max(0,parent.height-page.footerHeight-y)
        visible: height>=7 && !!page.selection
        readonly property var settings: page.selection?.gains ?? [0,0,0]
        readonly property int index: page.selection?.index ?? -1
        onSettingsChanged: requestPaint()
        onIndexChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if(visible)requestPaint()
        onPaint: {
            const ctx=getContext("2d");
            ctx.reset();
            if(width<8 || height<7 || !visible)return;
            const xs=[2,width/2,width-2];
            const ys=settings.map(value=>Math.max(1,Math.min(height-1,Preset.heightAt(value)*height)));
            ctx.strokeStyle=Qt.alpha(Colors.cyan,.23);
            ctx.lineWidth=.65;
            ctx.beginPath();
            for(const y of [height*.10,height*.50,height*.90]) {
                ctx.moveTo(0,y);ctx.lineTo(width,y);
            }
            for(const x of xs){ctx.moveTo(x,0);ctx.lineTo(x,height);}
            ctx.stroke();
            ctx.strokeStyle=Colors.cyan;
            ctx.lineWidth=1.0;
            ctx.beginPath();
            ctx.moveTo(xs[0],ys[0]);
            ctx.lineTo(xs[1],ys[1]);ctx.lineTo(xs[2],ys[2]);
            ctx.stroke();
            for(let n=0;n<3;n++){
                ctx.beginPath();
                ctx.arc(xs[n],ys[n],n===index?1.7:1,0,Math.PI*2);
                ctx.fillStyle=n===index?Colors.white:Colors.cyan;
                ctx.fill();
            }
        }
    }
    GohuText {
        objectName:"mediaDeckPx6EqDryLabel"
        anchors.bottom:parent.bottom
        width:parent.width
        text:page.live?(page.compact?"LIVE":"EQ LIVE"):(page.compact?"DRY":"EQ DRY")
        horizontalAlignment:Text.AlignHCenter
        color:Qt.alpha(Colors.cyan,.78)
        font.pixelSize:page.miniSize
    }
}
