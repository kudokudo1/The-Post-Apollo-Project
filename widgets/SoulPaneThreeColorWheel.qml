import QtQuick
import QtQuick.Controls as QQC
import "../components"
import "CreationStationPickerIcons.js" as PickerIcons

// Same actual Canvas hue/SV renderer, pointer geometry, curved solar star
// and ModeButton vector treatment as Creation Station. Ink belongs to Soul.
Item {
    id: root
    objectName: "soulPane3ColorWheel"
    required property var draft
    property var guideViewport:null
    readonly property var activeBoard:guideViewport?.doc?.selectedBoard??null
    readonly property bool cmyk:activeBoard?.metadata?.colorExpression==="CMYK"
    readonly property string boardScope:activeBoard?.id??""
    readonly property var backdropHole:wheel.visible?({x:0,y:wheel.y,width:root.width,height:wheel.height,ellipse:false}):null
    clip:true
    readonly property int gap:2
    readonly property real buttonSize:Math.max(0,Math.min(24,(width-gap)/2))
    readonly property int columns:width>=4*18+3*gap?4:2
    readonly property real actualCell:Math.max(0,Math.min(buttonSize,(width-(columns-1)*gap)/columns))
    readonly property real railHeight:Math.ceil(4/columns)*actualCell+(Math.ceil(4/columns)-1)*gap
    readonly property bool showRail:actualCell>=8&&height>=railHeight+12
    readonly property bool showReadout:width>=18&&height>=railHeight+48
    readonly property real readoutHeight:showReadout?readout.implicitHeight:0
    readonly property real swatchHeight:height>=70?inkSwatches.implicitHeight:0
    readonly property int channelCount:cmyk?4:3
    readonly property int minimumChannelWidth:18
    readonly property int channelGap:width<160?1:2
    readonly property real minimumChannels:channelCount*minimumChannelWidth+(channelCount-1)*channelGap
    readonly property real hexDesired:root.draft.selectedAlpha===0?76:width<148?42:50
    // Do not reserve a swatch column if its reservation would break the
    // hex/channel row. The swatches remain directly below the whole footer.
    readonly property bool sharedFooter:width>=38+hexDesired+gap+minimumChannels&&swatchHeight>0
    readonly property int footerInset:sharedFooter?38:0
    readonly property real footerHeight:Math.max(0,sharedFooter?Math.max(swatchHeight,(showRail?railHeight+gap:0)+readoutHeight+(showReadout?1:0)):(showRail?railHeight+gap:0)+readoutHeight+(showReadout?1:0)+swatchHeight)

    // The entire rectangular picker well, including the margins around
    // the wheel, sits at the same backing depth as the workspace.
    SoulWorkspaceRecess {
        objectName:"soulPane3WheelWell"
        anchors.left:parent.left;anchors.right:parent.right;anchors.top:wheel.top
        height:wheel.height
        visible:wheel.visible
        enabled:false
    }
    CreationStationColorWheel {
        id: wheel
        objectName:"soulPane3HsvWheel"
        draft:root.draft
        anchors.horizontalCenter:parent.horizontalCenter
        anchors.top:parent.top
        width:Math.max(0,Math.min(parent.width,parent.height-root.footerHeight))
        height:width
        visible:width>=10
    }
    Grid {
        id: shapes
        objectName:"soulPane3PickerShapeRail"
        anchors.top:wheel.bottom;anchors.topMargin:root.gap
        x:root.footerInset+Math.max(0,(parent.width-root.footerInset-width)/2)
        columns:root.columns;spacing:root.gap
        visible:root.showRail
        Repeater {
            model:[{id:"star",label:"Star"},{id:"square",label:"Square"},{id:"triangle",label:"Triangle"},{id:"circle",label:"Circle"}]
            ModeButton {
                id: button
                required property var modelData
                objectName:"soulPane3PickerShape_"+modelData.id
                width:root.actualCell;height:width
                customArtwork:true
                customPrimaryGlowSource:icon
                primaryGlowHost:slot
                labelGlowEnabled:false
                bordered:false
                labelText:modelData.label
                Item {
                    id:slot;anchors.fill:parent
                    Image {
                        id:icon
                        objectName:"soulPane3PickerIcon_"+button.modelData.id
                        width:Math.max(6,Math.min(16,button.width-4));height:width
                        anchors.centerIn:parent
                        sourceSize:Qt.size(16,16)
                        smooth:false
                        source:"data:image/svg+xml;base64,"+Qt.btoa(PickerIcons.svg(button.modelData.id,String(button.primaryColor)))
                    }
                }
                QQC.ToolTip.visible:pointerInside&&!pressed
                QQC.ToolTip.delay:650
                QQC.ToolTip.text:modelData.label
                selected:root.draft.pickerShape===modelData.id
                activeFocusOnTab:visible&&enabled
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Accessible.name:modelData.label+" HSV field"
                onTriggered:root.draft.selectShape(modelData.id)
                Keys.onReturnPressed:root.draft.selectShape(modelData.id)
                Keys.onSpacePressed:root.draft.selectShape(modelData.id)
            }
        }
    }
    Flow {
        id:readout
        objectName:"soulPane3InkReadout"
        anchors.top:root.showRail?shapes.bottom:wheel.bottom;anchors.topMargin:1
        x:root.footerInset
        width:Math.max(0,parent.width-root.footerInset);height:root.readoutHeight;spacing:root.gap
        visible:root.showReadout
        readonly property real hexWidth:Math.min(width,root.hexDesired)
        readonly property bool inlineChannels:width>=hexWidth+spacing+root.minimumChannels
        readonly property real cellWidth:Math.max(root.minimumChannelWidth,Math.min(32,Math.floor(((inlineChannels?width-hexWidth-spacing:width)-(root.channelCount-1)*root.channelGap)/root.channelCount)))
        readonly property real fieldHeight:cellWidth<22?23:14
        readonly property real channelsWidth:root.channelCount*cellWidth+(root.channelCount-1)*root.channelGap
        // Hex and all channels are the only two flow items. A whole channel
        // group may move below hex, but individual channels never wrap.
        Row{
            width:readout.hexWidth;height:readout.inlineChannels?readout.fieldHeight:14;spacing:width<50?1:2
            Rectangle {
                objectName:"soulPane3SelectedColor"
                width:parent.width<50?8:10;height:width;anchors.verticalCenter:parent.verticalCenter
                color:root.draft.selectedColor;border.width:1;border.color:Colors.white
            }
            GohuText {
                objectName:"soulPane3SelectedHex"
                width:Math.max(0,parent.width-parent.children[0].width-parent.spacing);height:parent.height
                text:root.draft.selectedAlpha===0?"TRANSPARENT":root.draft.selectedHex;color:Colors.white;font.pixelSize:parent.width<50?8:9
                elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter
            }
        }
        Item{
            id:channelGroup
            objectName:"soulPane3WheelChannelGroup"
            width:Math.min(readout.width,readout.channelsWidth)
            height:readout.fieldHeight+(overflow?channelScroll.reservedExtent:0)
            readonly property bool overflow:readout.channelsWidth>width+.1
            Flickable{
                id:channelView
                objectName:"soulPane3WheelChannelScroll"
                anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;height:readout.fieldHeight
                contentWidth:readout.channelsWidth;contentHeight:height
                clip:true;flickableDirection:Flickable.HorizontalFlick;boundsBehavior:Flickable.StopAtBounds;interactive:channelGroup.overflow
                function reveal(x,w){
                    if(x<contentX)contentX=x;
                    else if(x+w>contentX+width)contentX=Math.min(contentWidth-width,x+w-width);
                }
                onContentWidthChanged:contentX=Math.max(0,Math.min(contentX,contentWidth-width))
                onWidthChanged:contentX=Math.max(0,Math.min(contentX,contentWidth-width))
                WheelHandler{
                    target:null;enabled:channelGroup.overflow;blocking:true
                    onWheel:event=>{const d=event.angleDelta.x||event.angleDelta.y||event.pixelDelta.x||event.pixelDelta.y;if(d)channelView.contentX=Math.max(0,Math.min(channelView.contentWidth-channelView.width,channelView.contentX+(d<0?1:-1)*(readout.cellWidth+root.channelGap)));event.accepted=true;}
                }
                Row{
                    objectName:"soulPane3WheelChannels"
                    width:readout.channelsWidth;height:readout.fieldHeight;spacing:root.channelGap
                    Repeater{
                        model:root.cmyk?["c","m","y","k"]:["r","g","b"]
                        SoulWheelRgbInput{
                            required property string modelData
                            channel:modelData;draft:root.draft;cmyk:root.cmyk;boardScope:root.boardScope
                            width:readout.cellWidth;height:readout.fieldHeight
                            onEditingChanged:if(editing)channelView.reveal(x,width)
                        }
                    }
                }
            }
            NeonScrollBar{
                id:channelScroll;objectName:"soulPane3WheelChannelScrollbar"
                flickable:channelGroup.overflow?channelView:null;geometryHost:channelGroup
                orientation:Qt.Horizontal;boxLeftInset:0;boxRightEndInset:0;edgeInset:0
                barAreaWidth:5;barHandleWidth:3;railWidth:1;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
            }
        }
    }
    SoulInkSwatches{
        id:inkSwatches
        anchors.left:parent.left;anchors.bottom:parent.bottom;width:Math.min(parent.width,36);height:implicitHeight
        visible:root.swatchHeight>0;draft:root.draft;prefix:"soulPaneThree";guideViewport:root.guideViewport
    }
}
