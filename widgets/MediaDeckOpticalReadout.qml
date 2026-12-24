import QtQuick
import "../components"

// The display is a passive face of the optical owner's observed state.
// Its second pocket has no assigned varispeed/level owner, so no values
// are presented. Both recesses reuse the established PX5 screen walls.
Item {
    id: readout
    required property var housingPalette
    required property string statusText
    required property string trackText
    required property string timeText
    required property real secondaryWidth
    property real gap: 5
    readonly property bool active: statusText.length>0 || trackText.length>0 || timeText.length>0
    readonly property bool tall: height>=24
    readonly property real inner: Math.min(3,Math.floor(height/5))
    component Pocket: Item {
        Rectangle { anchors.fill: parent; color: Colors.dark }
        MediaDeckScreenBevel {
            anchors.fill: parent
            housingPalette: readout.housingPalette
            inner: readout.inner
        }
    }
    Pocket {
        id: main
        objectName: "mediaDeckOpticalMainDisplay"
        width: parent.width - (secondary.visible ? secondary.width+readout.gap : 0)
        height: parent.height
        MediaDeckSidecarScreenGlass {
            anchors.fill: parent
            anchors.margins: readout.inner
            lit: readout.active
        }
        GohuText {
            objectName: "mediaDeckOpticalMainDisplayLegend"
            x: readout.inner+3; y: 1
            width: parent.width-2*x; height: 8
            text: "TRACK  INDEX  MIN  SEC"
            visible: readout.tall
            font.pixelSize: 7
            horizontalAlignment: Text.AlignHCenter
            color: Qt.alpha(Colors.cyan,.58)
            elide: Text.ElideRight
        }
        MediaDeckScreenText {
            objectName: "mediaDeckOpticalStatusText"
            x: readout.inner+2
            y: readout.tall ? 9 : Math.round((parent.height-height)/2)
            width: Math.max(0,parent.width-2*x)
            height: readout.tall ? 10 : Math.min(12,parent.height-2)
            text: readout.statusText + (!readout.tall && readout.timeText ? "  "+readout.timeText : "")
            textFormat: Text.PlainText
            font.pixelSize: 8
            color: Colors.cyan
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }
        MediaDeckScreenText {
            objectName: "mediaDeckOpticalTimeText"
            anchors.right: parent.right
            anchors.rightMargin: readout.inner+2
            y: 19; height: 8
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
            x: readout.inner+2; y: 19; height: 8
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
        anchors.right: parent.right
        width: readout.secondaryWidth; height: parent.height
        visible: width>0
        MediaDeckSidecarScreenGlass {
            anchors.fill: parent
            anchors.margins: readout.inner
            lit: false
        }
        GohuText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 2; width: parent.width-4
            text: "VARISPEED"
            font.pixelSize: 7
            color: Qt.alpha(Colors.cyan,.56)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        GohuText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height-10; width: parent.width-4
            text: "LEVEL"
            font.pixelSize: 7
            color: Qt.alpha(Colors.cyan,.56)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        Accessible.role: Accessible.Graphic
        Accessible.name: "Varispeed and level display, unassigned"
    }
}
