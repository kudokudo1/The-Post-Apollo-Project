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
    property int section: 0 // TARGET / ACTIONS / DETAILS
    property string chosenVolume: ""
    function identity(volume) {
        return volume ? JSON.stringify([volume.id,volume.mountId??null,volume.mount]) : "";
    }
    readonly property var volume: volumes.find(v=>identity(v)===chosenVolume) ?? volumes[0] ?? null
    readonly property string volumeIdentity: identity(volume)
    readonly property string actionKey: StorageReclaim.key(volume)
    readonly property bool metadataKnown: volume?.state==="available" && validBytes(volume.usedBytes)
        && validBytes(volume.allocatedBytes) && volume.allocatedBytes>0 && volume.usedBytes<=volume.allocatedBytes
    readonly property bool physicalKnown: validBytes(volume?.unallocatedBytes) && validBytes(volume?.physicalTotalBytes)
        && volume.physicalTotalBytes>0 && volume.unallocatedBytes<=volume.physicalTotalBytes
    readonly property real metadataFraction: metadataKnown ? volume.usedBytes/volume.allocatedBytes : 0
    readonly property real physicalFraction: physicalKnown ? volume.unallocatedBytes/volume.physicalTotalBytes : 0
    readonly property color metadataInk: !metadataKnown ? Colors.white : metadataFraction>=.95 ? Colors.red
        : metadataFraction>=.85 ? Colors.orange : Colors.resourceColor("STORAGE")
    readonly property color physicalInk: !physicalKnown ? Colors.white : physicalFraction<.01 ? Colors.red
        : physicalFraction<.05 ? Colors.orange : Colors.cyan
    function validBytes(n) { return Number.isSafeInteger(n) && n>=0; }
    function bytes(n) { return validBytes(n) ? StorageReclaim.bytes(n) : "UNAVAILABLE"; }
    function selectSection(index) {
        if(index===section)return;
        StorageReclaim.disarm();section=index;body.flickable.contentY=0;
    }
    onSourceKeyChanged: { chosenVolume=""; StorageReclaim.disarm(); }
    onVolumeIdentityChanged: StorageReclaim.disarm()
    onActionKeyChanged: StorageReclaim.disarm()
    onVisibleChanged: {
        if (visible) StorageReclaim.checkHost()
        else StorageReclaim.disarm()
    }
    Component.onCompleted: if (visible) StorageReclaim.checkHost()
    Component.onDestruction: StorageReclaim.disarm()

    // Same pinned title, 24px instruments, divider and three-card anatomy as
    // the RAM CAP pane; metadata logic and device allocation are separate pools.
    component CapacityMeter: Column {
        id: meter
        required property string label
        required property string value
        required property bool known
        required property real fraction
        required property color ink
        property string labelName: ""
        property string barName: ""
        spacing: 2
        CpuPlusMemoryReadout {
            objectName: meter.labelName
            width: parent.width
            text: meter.label+" // "+meter.value
            color: meter.ink
            font.pixelSize: 10
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 8
        }
        Rectangle {
            objectName: meter.barName
            width: parent.width; height: 24
            color: Colors.black; border.width: 1; border.color: meter.ink; clip: true
            Rectangle {
                anchors.fill: parent; anchors.margins: 3
                color: meter.ink; opacity: meter.known ? .22 : 0
            }
            Rectangle {
                objectName: meter.barName+"Fill"
                x:3;y:3;height:Math.max(0,parent.height-6)
                width: meter.known ? Math.max(0,parent.width-6)*meter.fraction : 0
                color: meter.ink; opacity: .85
            }
        }
    }
    Column {
        id: header
        objectName: "cpuplusStoragePinned"
        anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top
        anchors.leftMargin:5;anchors.rightMargin:5;anchors.topMargin:6
        spacing:5
        CpuPlusMemoryReadout {
            objectName: "cpuplusStorageCapacityTitle"
            width:parent.width;height:25
            text: "STORAGE // "+(pane.volume ? "BTRFS "+pane.volume.mount : "UNAVAILABLE")
            color: pane.volume ? Colors.resourceColor("STORAGE") : Colors.orange
            font.pixelSize:11;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight
        }
        CapacityMeter {
            width: parent.width
            label: "METADATA USED"
            value: pane.metadataKnown ? pane.bytes(pane.volume.usedBytes)+" / "+pane.bytes(pane.volume.allocatedBytes)
                +" · "+(pane.metadataFraction*100).toFixed(2)+"%" : "UNAVAILABLE"
            known:pane.metadataKnown;fraction:pane.metadataFraction;ink:pane.metadataInk
            barName:"systemFilesystemMetadataBar";labelName:"systemFilesystemMetadataValue"
        }
        CapacityMeter {
            width: parent.width
            label: "DEVICE UNALLOCATED"
            value: pane.bytes(pane.volume?.unallocatedBytes)+(pane.physicalKnown ? " / "+pane.bytes(pane.volume.physicalTotalBytes) : "")
            known:pane.physicalKnown;fraction:pane.physicalFraction;ink:pane.physicalInk
            barName:"cpuplusStorageUnallocatedBar";labelName:"systemFilesystemUnallocated"
        }
        Rectangle { objectName:"cpuplusStorageCapacityDivider";width:parent.width;height:1;color:Colors.cyan }
        Grid {
            width:parent.width;columns:3;spacing:4
            Repeater {
                model:[
                    {label:"ACTUAL USED",value:pane.bytes(pane.metadataKnown?pane.volume.usedBytes:null),ink:pane.metadataInk},
                    {label:"TARGET",value:pane.volume?.mount??"—",ink:Colors.yellow},
                    {label:"TOTAL META",value:pane.bytes(pane.metadataKnown?pane.volume.allocatedBytes:null),ink:Colors.cyan}
                ]
                delegate: Rectangle {
                    required property var modelData
                    width:Math.max(0,(parent.width-8)/3);height:40
                    color:Colors.black;border.width:1;border.color:modelData.ink
                    Column {
                        anchors.fill:parent;anchors.margins:4;spacing:2
                        CpuPlusMemoryReadout {
                            width:parent.width;text:modelData.label;color:Colors.white
                            font.pixelSize:10;fontSizeMode:Text.HorizontalFit;minimumPixelSize:8;horizontalAlignment:Text.AlignHCenter
                        }
                        CpuPlusMemoryReadout {
                            width:parent.width;text:modelData.value;color:modelData.ink
                            font.pixelSize:13;fontSizeMode:Text.HorizontalFit;minimumPixelSize:8;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight
                        }
                    }
                }
            }
        }
    }
    NeonScrollPaneV2 {
        id: body
        objectName:"cpuplusStorageCapacityBody"
        anchors.top:header.bottom;anchors.topMargin:6
        anchors.left:header.left;anchors.right:header.right
        anchors.bottom:footer.top;anchors.bottomMargin:6
        availableExtent:Math.max(0,height)
        contentExtent:content.implicitHeight+4
        Column {
            id:content
            width:Math.max(0,parent.width-22);spacing:5
            CpuPlusMemoryReadout {
                visible:pane.volumes.length===0;width:parent.width;color:Colors.white;font.pixelSize:10
                text:"NO SUPPORTED MOUNTED BTRFS VOLUME";wrapMode:Text.Wrap
            }
            Column {
                objectName:"cpuplusStorageTargetBody"
                width:parent.width;spacing:4;visible:pane.section===0&&pane.volumes.length>0
                CpuPlusMemoryReadout {
                    width:parent.width;text:"TARGET // SELECT OBSERVED FILESYSTEM";color:Colors.magenta;font.pixelSize:11;wrapMode:Text.Wrap
                }
                Repeater {
                    model:pane.volumes
                    delegate:ActionButton {
                        required property var modelData
                        required property int index
                        objectName:"cpuplusStorageTarget-"+index
                        width:parent.width;height:28
                        label:"BTRFS "+String(modelData.mount??"")
                        selected:pane.identity(modelData)===pane.volumeIdentity
                        labelFontSizeMode:Text.HorizontalFit;labelMinimumPixelSize:8
                        onLeftClicked:{pane.chosenVolume=pane.identity(modelData);}
                    }
                }
                CpuPlusMemoryReadout {
                    width:parent.width;color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap
                    text:"METADATA ALLOCATION IS KERNEL MANAGED // NO MANUAL CAPACITY TARGET"
                }
            }
            Column {
                objectName:"cpuplusStorageActionsBody"
                width:parent.width;spacing:5;visible:pane.section===1&&pane.volume!==null
                CpuPlusMemoryReadout {
                    width:parent.width;text:"ACTIONS // "+(pane.volume?.mount??"");color:Colors.magenta;font.pixelSize:11;wrapMode:Text.Wrap
                }
                CpuPlusStorageReclaimControl { width:parent.width;volume:pane.volume }
            }
            Column {
                objectName:"cpuplusStorageDetailsBody"
                width:parent.width;spacing:4;visible:pane.section===2&&pane.volume!==null
                Repeater {
                    model:["DETAILS // BTRFS "+(pane.volume?.mount??""),
                        "VOLUME // "+(pane.volume?.id??"UNAVAILABLE"),
                        "DEVICES // "+(pane.volume?.devices?.join(", ")||"UNAVAILABLE"),
                        "METADATA FREE IN ALLOCATED GROUPS // "+pane.bytes(pane.metadataKnown?pane.volume.allocatedBytes-pane.volume.usedBytes:null),
                        "DEVICE UNALLOCATED // "+pane.bytes(pane.volume?.unallocatedBytes),
                        "PHYSICAL DEVICE CAPACITY // "+pane.bytes(pane.physicalKnown?pane.volume.physicalTotalBytes:null),
                        "METADATA BYTES ARE LOGICAL // DEVICE BYTES ARE PHYSICAL; DO NOT ADD THEM"]
                    delegate:CpuPlusMemoryReadout {
                        required property string modelData
                        width:parent.width;text:modelData;color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap
                    }
                }
            }
        }
    }
    Row {
        id:footer
        objectName:"cpuplusStorageCapBottomRail"
        anchors.left:header.left;anchors.right:header.right;anchors.bottom:parent.bottom
        height:28;spacing:4
        Repeater {
            model:["TARGET","ACTIONS","DETAILS"]
            delegate:ActionButton {
                required property string modelData
                required property int index
                objectName:"cpuplusStorageCap-"+modelData
                width:Math.max(0,(footer.width-8)/3);height:28
                label:modelData;selected:pane.section===index;contentPadding:2
                labelFontSizeMode:Text.HorizontalFit;labelMinimumPixelSize:8
                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                onLeftClicked:pane.selectSection(index)
            }
        }
    }
}
