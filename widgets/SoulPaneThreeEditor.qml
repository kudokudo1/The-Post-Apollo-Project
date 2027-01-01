import QtQuick
import "../components"
import "SoulPaneThreeControlStrip.js" as Strip
Item{
    id:root
    required property var draft
    property var guideViewport:null
    property int mode:1
    // An intentionally collapsed rail can be smaller than the controls
    // themselves. Keep every control in the same ordered, scrollable body
    // rather than hiding the ink selector or giving the picker negative size.
    // The picker flexes first; the footer never leaves the bottom edge
    // just to preserve a preferred wheel diameter. Below the smallest real
    // picker/slider viewport, keep the complete ordered body reachable.
    readonly property real minimumBody:Math.min(24,Math.max(10,root.width))
    clip:true
    readonly property real requiredHeight:footer.implicitHeight+controlStrip.implicitHeight+minimumBody
    readonly property real ungutteredRequiredHeight:Strip.footerHeight(root.width,Math.max(root.height,48),footer.channelCount)+Strip.plan(root.width).height+minimumBody
    readonly property bool overflow:height<ungutteredRequiredHeight
    function scrollVertical(delta){
        if(overflow&&delta)viewport.contentY=Math.max(0,Math.min(viewport.contentHeight-viewport.height,viewport.contentY+(delta<0?1:-1)*24));
    }
    readonly property var pickerHole:controls.item?.backdropHole??null
    readonly property var backdropHole:{
        if(!pickerHole)return null;
        const top=Math.max(0,pickerHole.y-viewport.contentY);
        const bottom=Math.min(root.height,pickerHole.y+pickerHole.height-viewport.contentY);
        return bottom>top?({x:pickerHole.x,y:top,width:pickerHole.width,height:bottom-top,ellipse:pickerHole.ellipse}):null;
    }
    Flickable{
        id:viewport
        objectName:"soulPane3CompactViewport"
        anchors.fill:parent
        anchors.rightMargin:root.overflow?rail.reservedExtent:0
        contentWidth:width;contentHeight:Math.max(height,root.requiredHeight)
        boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        interactive:root.overflow;clip:root.overflow
        onContentHeightChanged:contentY=Math.max(0,Math.min(contentY,contentHeight-height))
        onHeightChanged:contentY=Math.max(0,Math.min(contentY,contentHeight-height))
        onInteractiveChanged:if(!interactive)contentY=0
        WheelHandler{
            target:null;enabled:root.overflow;blocking:true
            onWheel:event=>{const dy=event.angleDelta.y||event.pixelDelta.y;root.scrollVertical(dy);event.accepted=true;}
        }
        Item{
            width:viewport.width;height:viewport.contentHeight
            Loader{
                id:controls;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:controlStrip.top
                sourceComponent:root.mode===1?wheelComponent:sliderComponent
            }
            SoulPaneThreeControlStrip{
                id:controlStrip;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:footer.top
                height:implicitHeight;draft:root.draft;mode:root.mode;verticalOverflow:root.overflow;paletteProof:root.guideViewport?.paletteProof??null
                onVerticalWheelRequested:delta=>root.scrollVertical(delta)
            }
            SoulPaneThreeInkFooter{
                id:footer;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
                availableHeight:Math.max(root.height,48);height:implicitHeight
                draft:root.draft;guideViewport:root.guideViewport
            }
        }
    }
    NeonScrollBar{
        id:rail;objectName:"soulPane3CompactScrollbar";flickable:root.overflow?viewport:null;geometryHost:root
        orientation:Qt.Vertical;boxLeftInset:0;boxRightEndInset:0;edgeInset:0
        handleStyle:root.mode===2?"star":"bar";starSceneGraphRenderer:true;starAreaWidth:10;starHandleSize:9;
        barAreaWidth:5;barHandleWidth:3;railWidth:1;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
    }
    Component{id:wheelComponent;SoulPaneThreeColorWheel{draft:root.draft;guideViewport:root.guideViewport;standaloneFooter:false}}
    Component{id:sliderComponent;SoulPaneThreeColorSliders{draft:root.draft;guideViewport:root.guideViewport;standaloneFooter:false}}
}
