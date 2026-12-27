import QtQuick
import "../components"

// Actual owned mix level readback, never the default output device or SYS.
Item {
    id: plate
    objectName: "mediaDeckPx6MasterReadout"
    required property bool available
    required property real volume
    readonly property bool valid: available && Number.isFinite(volume) && volume>=0 && volume<=1
    Accessible.role: Accessible.Indicator
    Accessible.name: valid ? "PX-6 master mix output "+Math.round(volume*100)+" percent" : "PX-6 master mix unavailable"
    GohuText {
        text: "MASTER"
        color: Colors.cyan
        font.pixelSize: 8
        width: parent.width
        elide: Text.ElideRight
    }
    GohuText {
        objectName: "mediaDeckPx6MasterValue"
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height*.30)
        width: parent.width
        text: plate.valid ? Math.round(plate.volume*100)+"%" : "NO MIX"
        color: plate.valid ? Colors.white : Qt.alpha(Colors.white,.65)
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Math.min(14,Math.max(7,Math.floor(width/4.7)))
        elide: Text.ElideRight
    }
    Rectangle {
        x: 3; y: Math.round(parent.height*.60)
        width: Math.max(0,parent.width-6)
        height: Math.max(4,Math.round(parent.height*.09))
        color: "transparent"
        border.color: Qt.alpha(Colors.cyan,.55)
        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 1
            width: plate.valid ? Math.max(0,(parent.width-2)*plate.volume) : 0
            height: Math.max(0,parent.height-2)
            color: Colors.cyan
        }
    }
    GohuText {
        anchors.bottom: parent.bottom
        width: parent.width
        text: "MIX OUT"
        color: Qt.alpha(Colors.cyan,.8)
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 7
        elide: Text.ElideRight
    }
}
