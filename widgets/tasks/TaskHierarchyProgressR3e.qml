import QtQuick
import "../../components"

Item {
    id: root
    property var progress: null
    property string caption: ""
    readonly property bool known: progress !== null && progress !== undefined
        && Number.isInteger(progress.done) && Number.isInteger(progress.total)
        && progress.done >= 0 && progress.total >= progress.done
    readonly property real fraction: known && progress.total > 0 ? progress.done / progress.total : 0
    readonly property string displayText: !known ? "UNVERIFIED" : progress.total === 0 ? "EMPTY" :
        progress.done + "/" + progress.total + " // " + Math.round(fraction*100) + "%"
    implicitHeight: 16
    TaskGlowText {
        id: counts
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width,Math.max(78,implicitWidth))
        height: parent.height
        text: root.displayText
        color: Colors.white
        font.pixelSize: 9
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
    }
    TaskGlowText {
        id: label
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: root.caption.length ? Math.min(92,Math.max(0,parent.width-counts.width-30)) : 0
        height: parent.height
        text: root.caption
        color: Colors.magenta
        font.pixelSize: 9
        elide: Text.ElideRight
    }
    Rectangle {
        id: rail
        anchors.left: label.right
        anchors.leftMargin: root.caption.length ? 4 : 0
        anchors.right: counts.left
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        height: 8
        color: Colors.dark
        border.color: Colors.cyan
        clip: true
        Rectangle {
            objectName: "progressFill"
            x: 1; y: 1
            width: Math.max(0,rail.width-2)*root.fraction
            height: 6
            color: root.known && root.progress.total>0 && root.progress.done===root.progress.total
                ? Colors.omnitrix : Colors.green
        }
    }
}
