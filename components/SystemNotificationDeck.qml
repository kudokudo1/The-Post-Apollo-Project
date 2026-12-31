import QtQuick
import "../services/hub/ApolloHubTimePolicy.js" as LocalTime
import "SystemResourceRecipe.js" as ResourceRecipe
// Immutable observation readout. Same glyph and subject ink as CPU++ SYSTEM.
Item {
    id:root
    objectName:"systemNotificationDeck"
    required property var snapshot
    property bool use24Hour:false
    property bool compact:false
    // One selectable face and one canonical sampled mask per visible run.
    // White labels/suffixes keep their face while inheriting the subject halo.
    property bool glowEnabled:true
    component SystemInk: GohuText {
        id:face
        property color haloInk:color
        Loader {
            objectName:"systemMetricHashMask"
            anchors.fill:parent
            z:-1
            active:root.glowEnabled&&face.visible&&face.width>0&&face.height>0&&face.text.length>0&&GraphicsInfo.api!==GraphicsInfo.Software
            sourceComponent:TextHashInkMask { glyph:face; markup:face.text; ink:face.haloInk }
        }
    }
    readonly property int rowHeight:compact?59:67
    readonly property int valueSize:compact?21:24
    readonly property int iconSize:compact?32:36
    implicitHeight:snapshot?.kind==="system"?3*rowHeight+12+15:0
    height:implicitHeight
    Column{
        width:root.width;spacing:4
        Repeater{
            model:root.snapshot?.kind==="system"?[0,1,2]:[]
            Row{
                required property int modelData
                width:root.width;height:root.rowHeight;spacing:5
                Repeater{
                    model:2
                    Item{
                        id:cell
                        required property int index
                        readonly property int slot:parent.modelData*2+index
                        readonly property var reading:slot<5?root.snapshot.rows[slot]:({category:"NETWORK",label:"NETWORK",value:null})
                        readonly property color ink:Colors.resourceColor(reading.category)
                        readonly property bool network:slot===5
                        objectName:"systemNotificationGroup_"+reading.category
                        width:(root.width-5)/2;height:root.rowHeight
                        SystemInk{
                            id:glyph;objectName:"systemNotificationIcon_"+parent.reading.category
                            text:ResourceRecipe.glyph(parent.reading.category,"")
                            color:parent.ink;font.pixelSize:root.iconSize
                            width:root.iconSize+4;height:root.rowHeight
                            horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                        }
                        Column{
                            anchors.left:glyph.right;anchors.right:parent.right;anchors.leftMargin:3
                            anchors.verticalCenter:parent.verticalCenter;spacing:1
                            SystemInk{
                                width:parent.width;objectName:"systemNotificationLabel_"+cell.reading.category
                                text:cell.reading.label;color:Colors.white;haloInk:cell.ink;font.pixelSize:root.compact?10:11;elide:Text.ElideRight
                            }
                            Row{
                                id:valueRow;visible:!cell.network;height:visible?root.valueSize+8:0;spacing:1
                                SystemInk{
                                    objectName:"systemNotificationValue_"+cell.reading.category
                                    text:cell.reading.value===null?"N/A":cell.reading.value.toFixed(1)
                                    color:cell.reading.value===null?Colors.white:cell.ink;haloInk:cell.ink;font.pixelSize:root.valueSize
                                }
                                SystemInk{text:"%";visible:cell.reading.value!==null;color:Colors.white;haloInk:cell.ink;font.pixelSize:12;anchors.verticalCenter:parent.verticalCenter}
                            }
                            Column{
                                id:netRows;visible:cell.network;height:visible?implicitHeight:0;spacing:1
                                SystemInk{visible:!root.snapshot?.network;objectName:cell.network?"systemNotificationNetworkUnavailable":"";text:"N/A";color:Colors.white;haloInk:cell.ink;font.pixelSize:root.valueSize}
                                Repeater{
                                    model:cell.network&&root.snapshot?.network?[0,1,2]:[]
                                    Row{
                                        required property int modelData;spacing:2
                                        SystemInk{objectName:"systemNotificationNetworkValue_"+modelData;text:String(root.snapshot.network[modelData]);color:Colors.cyan;font.pixelSize:12}
                                        SystemInk{text:["UP","DOWN","OTHER"][modelData];color:Colors.white;haloInk:cell.ink;font.pixelSize:12}
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        NotificationTimeText{objectName:"systemNotificationObservedTime";width:parent.width;glowEnabled:root.glowEnabled;use24Hour:root.use24Hour;rawText:root.snapshot?.observedAt?"OBSERVED // "+LocalTime.observedUtcLabel(root.snapshot.observedAt,root.use24Hour):"OBSERVATION TIME UNAVAILABLE";font.pixelSize:10;color:Colors.white;elide:Text.ElideRight}
    }
}
