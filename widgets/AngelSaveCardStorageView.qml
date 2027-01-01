import QtQuick
import "../components"

// View-only companion to the owner endpoint; no position, window, or
// file access of its own. The host chooses where to present this view.
Rectangle {
    id: view
    required property var owner
    objectName:"angelSaveCardStorageView"
    visible:owner.saveCardStorageMounted && owner.saveCardStorageViewOpen
    color:Colors.dark
    clip:true
    Column {
        anchors.fill:parent
        anchors.margins:6
        spacing:4
        GohuText { width:parent.width; text:"ANGEL / INTERNAL STORAGE"; color:Colors.cyan; font.pixelSize:13; elide:Text.ElideRight }
        GohuText { width:parent.width; text:"SD CARD / READ ONLY"; color:Colors.blue; font.pixelSize:10 }
        Item {
            width:parent.width
            height:Math.max(0,parent.height-62)
            ListView {
                id: storageRows
                objectName:"angelSaveCardStorageRows"
                anchors.fill:parent
                clip:true
                model:view.visible ? view.owner.saveCardStorageRows : []
                delegate:Row {
                    required property var modelData
                    width:Math.max(0,ListView.view.width-storageRail.reservedExtent)
                    height:18
                    GohuText { width:parent.width*.46; text:parent.modelData.title; elide:Text.ElideRight;
                        color:parent.modelData.section ? Colors.cyan : Colors.white; font.pixelSize:10 }
                    GohuText { width:parent.width*.54; text:parent.modelData.detail; elide:Text.ElideRight;
                        color:parent.modelData.section ? Colors.blue : Colors.cyan; font.pixelSize:9 }
                }
            }
            NeonScrollBar {
                id: storageRail
                objectName: "angelSaveCardStorageRail"
                flickable: storageRows
                geometryMode: "viewport"
                accountForContentOrigin: true
            }
        }
        ActionButton {
            objectName:"angelSaveCardStorageClose"
            label:"CLOSE VIEW"
            width:parent.width
            height:20
            available:view.owner.saveCardStorageMounted
            onTriggered:view.owner.closeStorageView()
        }
    }
}
