import QtQuick
import qs.services.storage
import "../../components"

Item {
    id: pane
    objectName: "cpuplusStorageCapacityControls"
    required property var selectedEntry
    readonly property string sourceKey: String(selectedEntry && selectedEntry.id || "")
    readonly property var volumes: selectedEntry && Array.isArray(selectedEntry.filesystemMetadata)
        ? selectedEntry.filesystemMetadata : []
    onSourceKeyChanged: StorageReclaim.disarm()
    onVisibleChanged: {
        if (visible) StorageReclaim.checkHost()
        else StorageReclaim.disarm()
    }
    Component.onCompleted: if (visible) StorageReclaim.checkHost()
    Component.onDestruction: StorageReclaim.disarm()

    NeonScrollPaneV2 {
        anchors.fill: parent
        availableExtent: height
        contentExtent: content.implicitHeight + 4
        Column {
            id: content
            width: Math.max(0,parent.width-22)
            spacing: 8
            GohuText {
                width: parent.width
                text: "STORAGE // CAPACITY"
                color: Colors.resourceColor("STORAGE")
                font.pixelSize: 12
            }
            Rectangle { width:parent.width; height:1; color:Colors.resourceColor("STORAGE") }
            GohuText {
                visible: pane.volumes.length===0
                width: parent.width
                font.pixelSize: 10
                color: Colors.white
                text: "NO SUPPORTED MOUNTED BTRFS VOLUME"
                wrapMode: Text.Wrap
            }
            Repeater {
                model: pane.visible ? pane.volumes : []
                delegate: Column {
                    required property var modelData
                    width: parent.width
                    spacing: 5
                    SystemSlashText {
                        width: parent.width
                        plainValue: "TARGET // BTRFS "+String(parent.modelData.mount||"")
                        color: Colors.resourceColor("STORAGE")
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                    }
                    CpuPlusStorageReclaimControl {
                        width: parent.width
                        volume: parent.modelData
                    }
                }
            }
        }
    }
}
