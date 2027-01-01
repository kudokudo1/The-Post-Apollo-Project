import QtQuick
import "../components"
import "CreationStationColorMath.js" as ColorMath


// RGB and HSV are two views of exactly the same Soul-local front-slot ink.
// No separate color, palette authority, or alpha range is introduced here.
Item {
    id: root
    objectName: "soulPane3ColorSliders"
    required property var draft
    property var guideViewport:null
    property bool standaloneFooter:true
    clip:true
    // Keep the existing standalone reader/editor API used by native callers.
    readonly property var rgb:ColorMath.rgb(draft.hue,draft.saturation,draft.brightness)
    function setChannel(key,value){return draft.setChannel(key,value);}
    function channelValue(key){return draft.channelValue(key);}
    function channelInk(key,x){
        if(key==="h")return ColorMath.hex(x,1,1);
        if(key==="s")return ColorMath.hex(draft.hue,x,draft.brightness);
        if(key==="v")return ColorMath.hex(draft.hue,draft.saturation,x);
        const p={r:rgb.r,g:rgb.g,b:rgb.b};p[key]=x;return Qt.rgba(p.r,p.g,p.b,1);
    }
    Flickable {
        id: workspace
        objectName:"soulPane3SliderWorkspace"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        anchors.rightMargin:rail.visible?rail.reservedExtent+2:0
        anchors.bottom:standaloneStrip.top
        anchors.bottomMargin:standaloneStrip.visible?2:0
        clip:true;contentWidth:width;contentHeight:column.implicitHeight
        boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        interactive:contentHeight>height
        Column {
            id:column
            width:workspace.width;spacing:2
            Repeater {
                model:[{id:"hsv",title:"SV",channels:[{id:"s",label:"Saturation",max:100},{id:"v",label:"Brightness",max:100}]},
                       {id:"rgb",title:"RGB",channels:[{id:"r",label:"Red",max:255},{id:"g",label:"Green",max:255},{id:"b",label:"Blue",max:255}]}]
                Column {
                    required property var modelData
                    width:column.width;spacing:2
                    GohuText {
                        width:parent.width;height:11;text:modelData.title;color:Colors.cyan;font.pixelSize:9
                    }
                    Repeater {
                        model:modelData.channels
                        SoulP3ChannelRow{draft:root.draft;width:column.width;paletteProof:root.guideViewport?.paletteProof??null}
                    }
                }
            }
        }
    }
    NeonScrollBar {
        id:rail;objectName:"soulPane3SliderScrollbar"
        flickable:workspace;orientation:Qt.Vertical;preserveDragOffset:true;captureNestedPaneWheel:false
        handleStyle:"star";starSceneGraphRenderer:true;starAreaWidth:12;starHandleSize:10
        x:workspace.x+workspace.width+2;y:workspace.y;height:workspace.height
        visible:workspace.contentHeight>workspace.height
    }
    Loader {
        id:standaloneStrip;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:footer.top
        active:root.standaloneFooter;visible:active
        sourceComponent:SoulPaneThreeControlStrip{draft:root.draft;mode:2;paletteProof:root.guideViewport?.paletteProof??null}
        height:item?.implicitHeight??0
    }
    Loader{
        id:footer;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        active:root.standaloneFooter;height:item?.implicitHeight??0;visible:active
        sourceComponent:SoulPaneThreeInkFooter{availableHeight:root.height
        draft:root.draft;guideViewport:root.guideViewport
        swatchPrefix:"soulPaneThreeSliders";hexObjectName:"soulPane3SliderHex";inputPrefix:"soulPane3SliderChannel";groupPrefix:"soulPane3SliderChannel"
    }
    }
}
