import QtQuick
import "../components"

// One persistent footer for wheel and slider views. Width/height are derived
// only from the pane and active document expression, never mode or ink value.
Item{
    id:root
    objectName:"soulPane3InkFooter"
    required property var draft
    property var guideViewport:null
    property real availableHeight:parent?.height??0
    property string swatchPrefix:"soulPaneThree"
    property string hexObjectName:"soulPane3SelectedHex"
    property string inputPrefix:""
    property string groupPrefix:"soulPane3Wheel"
    readonly property var activeBoard:guideViewport?.doc?.selectedBoard??null
    readonly property bool cmyk:activeBoard?.metadata?.colorExpression==="CMYK"
    readonly property bool grayscale:activeBoard?.metadata?.colorExpression==="Grayscale"
    readonly property string boardScope:activeBoard?.id??""
    readonly property var channelKeys:cmyk?["c","m","y","k"]:grayscale?["gray"]:["r","g","b"]
    readonly property int channelCount:channelKeys.length
    readonly property int gap:2
    readonly property int minimumChannelWidth:18
    readonly property int channelGap:width<160?1:2
    readonly property real minimumChannels:channelCount*minimumChannelWidth+(channelCount-1)*channelGap
    readonly property real hexDesired:width<148?42:50
    readonly property bool swatchesFitBesideFields:width>=38+hexDesired+gap+minimumChannels
    // P3's own ink selector must remain reachable in Wheel AND Slider;
    // its compact geometry is independent of the picker mode and ink state.
    readonly property bool showFooter:width>=18&&availableHeight>=48
    readonly property bool sharedFooter:swatchesFitBesideFields&&showFooter
    readonly property real swatchHeight:showFooter?inkSwatches.implicitHeight:0
    readonly property int footerInset:sharedFooter?38:0
    visible:showFooter
    implicitHeight:showFooter?(sharedFooter?Math.max(swatchHeight,readout.implicitHeight):readout.implicitHeight+swatchHeight):0
    Flow {
        id:readout
        objectName:"soulPane3InkReadout"
        anchors.bottom:parent.bottom
        x:root.footerInset
        width:Math.max(0,parent.width-root.footerInset);height:implicitHeight;spacing:root.gap
        visible:root.showFooter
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
                color:root.guideViewport?.paletteProof?.color(root.draft.selectedColor)??root.draft.selectedColor;border.width:1;border.color:Colors.white
            }
            GohuText {
                objectName:root.hexObjectName
                width:Math.max(0,parent.width-parent.children[0].width-parent.spacing);height:parent.height
                text:root.draft.selectedAlpha===0?"TRANSPARENT":root.draft.selectedHex;color:Colors.white;font.pixelSize:parent.width<50?8:9
                elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter
            }
        }
        Item{
            id:channelGroup
            objectName:root.groupPrefix+"ChannelGroup"
            width:Math.min(readout.width,readout.channelsWidth)
            height:readout.fieldHeight+(overflow?channelScroll.reservedExtent:0)
            readonly property bool overflow:readout.channelsWidth>width+.1
            Flickable{
                id:channelView
                objectName:root.groupPrefix+"ChannelScroll"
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
                    objectName:root.groupPrefix+"Channels"
                    width:readout.channelsWidth;height:readout.fieldHeight;spacing:root.channelGap
                    Repeater{
                        model:root.channelKeys
                        SoulWheelRgbInput{
                            required property string modelData
                            channel:modelData;draft:root.draft;cmyk:root.cmyk;boardScope:root.boardScope;namePrefixOverride:root.inputPrefix
                            width:readout.cellWidth;height:readout.fieldHeight
                            onEditingChanged:if(editing)channelView.reveal(x,width)
                        }
                    }
                }
            }
            NeonScrollBar{
                id:channelScroll;objectName:root.groupPrefix+"ChannelScrollbar"
                flickable:channelGroup.overflow?channelView:null;geometryHost:channelGroup
                orientation:Qt.Horizontal;boxLeftInset:0;boxRightEndInset:0;edgeInset:0
                barAreaWidth:5;barHandleWidth:3;railWidth:1;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
            }
        }
    }
    SoulInkSwatches{
        id:inkSwatches
        anchors.left:parent.left
        anchors.bottom:root.sharedFooter?parent.bottom:readout.top
        width:Math.min(parent.width,root.sharedFooter?36:50);height:implicitHeight
        sideLimit:root.availableHeight>=150&&root.sharedFooter?22:14
        inlineClear:!root.sharedFooter&&width>=30
        visible:root.swatchHeight>0;draft:root.draft;prefix:root.swatchPrefix;guideViewport:root.guideViewport
    }
}
