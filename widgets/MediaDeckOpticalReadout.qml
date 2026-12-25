import QtQuick
import "../components"

// Passive optical-owner readback. The legends are engraved on the chassis,
// never drawn inside the apertures. Auxiliary pockets light only for exact owner readback.
Item {
    id: readout
    required property var housingPalette
    required property string statusText
    property string displayStatusText: statusText
    required property string trackText
    required property string timeText
    property string varispeedText: ""
    property string lineLevelText: ""
    required property real secondaryWidth
    property real gap: 5
    readonly property bool active: statusText.length>0 || trackText.length>0 || timeText.length>0
    readonly property real legendHeight: height>=20 ? 8 : 0
    readonly property real pocketHeight: Math.max(0,height-legendHeight)
    readonly property bool tall: pocketHeight>=20
    readonly property real inner: Math.min(3,Math.floor(pocketHeight/8))
    // The whole bank stays inside the existing reserved lane. Do not draw
    // microscopic auxiliary displays on compact cases or erase track readback.
    readonly property bool auxiliaryFit: secondaryWidth>0 && width>=178 && height>=24
    readonly property real auxiliaryWidth: auxiliaryFit
        ? Math.min(44,secondaryWidth,Math.floor((width-90-2*gap)/2)) : 0

    component Legend: GohuText {
        height: readout.legendHeight
        visible: height>0 && width>0
        font.pixelSize: 7
        color: Qt.alpha(Colors.cyan,.60)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    component Pocket: Item {
        property bool powered: false
        Rectangle { anchors.fill: parent; color: Colors.dark }
        MediaDeckScreenBevel {
            anchors.fill: parent
            housingPalette: readout.housingPalette
            balancedSidewalls: true
            inner: readout.inner
        }
        // The same inner glass and molded wall recipe as the other Hi-Fi
        // screens; the exterior legend does not cast sampled text glow.
        MediaDeckSidecarScreenGlass {
            anchors.fill: parent
            anchors.margins: readout.inner
            lit: parent.powered
        }
    }
    Legend {
        objectName: "mediaDeckOpticalMainDisplayLegend"
        x: main.x; width: main.width
        text: "TRACK  INDEX  MIN  SEC"
    }
    Legend {
        objectName: "mediaDeckOpticalVarispeedLegend"
        x: secondary.x; width: secondary.width
        text: "VARISPEED"
    }
    Legend {
        objectName: "mediaDeckOpticalLineLevelLegend"
        x: lineLevel.x; width: lineLevel.width
        text: "LINE LEVEL"
    }
    Pocket {
        id: main
        objectName: "mediaDeckOpticalMainDisplay"
        powered: readout.active
        y: readout.legendHeight
        width: parent.width - (readout.auxiliaryFit ? 2*(readout.auxiliaryWidth+readout.gap) : 0)
        height: readout.pocketHeight
        MediaDeckScreenText {
            objectName: "mediaDeckOpticalStatusText"
            x: readout.inner+2
            y: readout.tall ? readout.inner : Math.round((parent.height-height)/2)
            width: Math.max(0,parent.width-2*x)
            height: readout.tall ? 8 : Math.min(12,parent.height-2)
            text: readout.displayStatusText + (!readout.tall && readout.timeText ? "  "+readout.timeText : "")
            textFormat: Text.PlainText
            font.pixelSize: 8
            color: Colors.cyan
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            Accessible.role: Accessible.StaticText
            Accessible.name: readout.statusText + (!readout.tall && readout.timeText ? "  "+readout.timeText : "")
        }
        MediaDeckScreenText {
            objectName: "mediaDeckOpticalTimeText"
            anchors.right: parent.right
            anchors.rightMargin: readout.inner+2
            y: parent.height-readout.inner-height; height: 8
            width: Math.min(44,implicitWidth)
            visible: readout.tall && !!readout.timeText
            text: readout.timeText
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignRight
            font.pixelSize: 8; color: Colors.cyan
            Accessible.role: Accessible.StaticText
            Accessible.name: "Elapsed " + readout.timeText
        }
        MediaDeckScreenText {
            objectName: "mediaDeckOpticalTrackText"
            x: readout.inner+2; y: parent.height-readout.inner-height; height: 8
            width: Math.max(0,parent.width-2*x-(readout.timeText ? 46 : 0))
            visible: readout.tall && !!readout.trackText
            text: readout.trackText
            textFormat: Text.PlainText
            font.pixelSize: 8; color: Colors.cyan
            elide: Text.ElideRight
            Accessible.role: Accessible.StaticText
            Accessible.name: readout.trackText
        }
    }
    Pocket {
        id: secondary
        objectName: "mediaDeckOpticalSecondaryDisplay"
        x: main.width+readout.gap
        y: readout.legendHeight
        width: readout.auxiliaryWidth
        height: readout.pocketHeight
        visible: readout.auxiliaryFit
        powered: !!readout.varispeedText
        Accessible.role: Accessible.StaticText
        Accessible.name: "Varispeed " + (readout.varispeedText || "unavailable")
        MediaDeckScreenText {
            anchors.centerIn:parent;visible:secondary.powered
            text:readout.varispeedText;font.pixelSize:9;color:Colors.cyan
        }
    }
    Pocket {
        id: lineLevel
        objectName: "mediaDeckOpticalLineLevelDisplay"
        anchors.right: parent.right
        y: readout.legendHeight
        width: readout.auxiliaryWidth
        height: readout.pocketHeight
        visible: readout.auxiliaryFit
        powered: !!readout.lineLevelText
        Accessible.role: Accessible.StaticText
        Accessible.name: "Line level " + (readout.lineLevelText || "unavailable")
        MediaDeckScreenText {
            anchors.centerIn:parent;visible:lineLevel.powered
            text:readout.lineLevelText;font.pixelSize:9;color:Colors.cyan
        }
    }
}
