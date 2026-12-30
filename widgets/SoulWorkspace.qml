import QtQuick
import "../components"

Item {
    id:root
    objectName:"soulWorkspace"
    required property var draft
    required property bool editorOpen
    signal editorRequested(bool on)
    signal closeRequested()
    readonly property int gap:5
    function raw(id){return draft.visibleRail(id)?draft.extent(id):0;}
    function gapFor(size){return size>0?gap:0;}
    readonly property real topBudget:Math.max(0,height-Math.min(80,height*.40)-gapFor(raw("upper-1"))-gapFor(raw("upper-2")))
    readonly property real topFactor:Math.min(1,topBudget/Math.max(1,raw("upper-1")+raw("upper-2")))
    readonly property real upper1:Math.floor(raw("upper-1")*topFactor)
    readonly property real upper2:Math.floor(raw("upper-2")*topFactor)
    readonly property real verticalStart:upper1+gapFor(upper1)+upper2+gapFor(upper2)
    readonly property real bodyHeight:Math.max(0,height-verticalStart)
    readonly property real sideBudget:Math.max(0,width-Math.min(100,width*.40)-gapFor(raw("left-outer"))-gapFor(raw("left-inner"))-gapFor(raw("right-inner"))-gapFor(raw("right-outer")))
    readonly property real sideFactor:Math.min(1,sideBudget/Math.max(1,raw("left-outer")+raw("left-inner")+raw("right-inner")+raw("right-outer")))
    readonly property real lo:Math.floor(raw("left-outer")*sideFactor)
    readonly property real li:Math.floor(raw("left-inner")*sideFactor)
    readonly property real ri:Math.floor(raw("right-inner")*sideFactor)
    readonly property real ro:Math.floor(raw("right-outer")*sideFactor)
    readonly property real leftInset:lo+gapFor(lo)+li+gapFor(li)
    readonly property real rightInset:ro+gapFor(ro)+ri+gapFor(ri)
    function railActual(id){return ({"upper-1":upper1,"upper-2":upper2,"left-outer":lo,"left-inner":li,"right-inner":ri,"right-outer":ro})[id]??0;}
    function resizeRail(id,value){
        const rail=draft.rail(id);if(!rail||!draft.visibleRail(id)||!Number.isFinite(value))return false;
        const others=draft.rails.filter(r=>r.id!==id&&r.horizontal===rail.horizontal&&draft.visibleRail(r.id)).reduce((sum,r)=>sum+draft.extent(r.id),0);
        const cap=Math.max(rail.min,Math.min(rail.max,Math.floor((rail.horizontal?topBudget:sideBudget)-others)));
        return draft.setExtent(id,Math.round(Math.max(rail.min,Math.min(cap,value))));
    }
    function invoke(id){
        if(id==="settings")editorRequested(!editorOpen);
        else if(id==="back")closeRequested();
        else if(id==="workspace"){editorRequested(false);central.forceActiveFocus();}
        else if(id==="show-all")draft.showAll();
    }
    SoulLayoutRail{
        activeToolId:root.editorOpen?"settings":"";railId:"upper-1";draft:root.draft;x:0;y:0;width:root.width;height:root.upper1;visible:height>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        activeToolId:root.editorOpen?"settings":"";railId:"upper-2";draft:root.draft;x:0;y:root.upper1+root.gapFor(root.upper1);width:root.width;height:root.upper2;visible:height>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        activeToolId:root.editorOpen?"settings":"";railId:"left-outer";draft:root.draft;x:0;y:root.verticalStart;width:root.lo;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        activeToolId:root.editorOpen?"settings":"";railId:"left-inner";draft:root.draft;x:root.lo+root.gapFor(root.lo);y:root.verticalStart;width:root.li;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        activeToolId:root.editorOpen?"settings":"";railId:"right-outer";draft:root.draft;x:root.width-root.ro;y:root.verticalStart;width:root.ro;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        activeToolId:root.editorOpen?"settings":"";railId:"right-inner";draft:root.draft;x:root.width-root.ro-root.gapFor(root.ro)-root.ri;y:root.verticalStart;width:root.ri;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulRailBoundary{railId:"upper-1";workspace:root;horizontalRail:true;direction:1;x:0;y:root.upper1;width:root.width;height:root.gap;visible:root.upper1>0}
    SoulRailBoundary{railId:"upper-2";workspace:root;horizontalRail:true;direction:1;x:0;y:root.upper1+root.gapFor(root.upper1)+root.upper2;width:root.width;height:root.gap;visible:root.upper2>0}
    SoulRailBoundary{railId:"left-outer";workspace:root;horizontalRail:false;direction:1;x:root.lo;y:root.verticalStart;width:root.gap;height:root.bodyHeight;visible:root.lo>0}
    SoulRailBoundary{railId:"left-inner";workspace:root;horizontalRail:false;direction:1;x:root.lo+root.gapFor(root.lo)+root.li;y:root.verticalStart;width:root.gap;height:root.bodyHeight;visible:root.li>0}
    SoulRailBoundary{railId:"right-outer";workspace:root;horizontalRail:false;direction:-1;x:root.width-root.ro-root.gap;y:root.verticalStart;width:root.gap;height:root.bodyHeight;visible:root.ro>0}
    SoulRailBoundary{railId:"right-inner";workspace:root;horizontalRail:false;direction:-1;x:root.width-root.ro-root.gapFor(root.ro)-root.ri-root.gap;y:root.verticalStart;width:root.gap;height:root.bodyHeight;visible:root.ri>0}
    FocusScope{
        id:central
        objectName:"soulCentralWorkspace"
        x:root.leftInset;y:root.verticalStart;width:Math.max(0,root.width-root.leftInset-root.rightInset);height:root.bodyHeight
        clip:true;activeFocusOnTab:true
        Rectangle{anchors.fill:parent;color:Colors.black;opacity:.30}
        PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.48}
        Item{
            id:contentArea
            objectName:"soulWorkspaceViewportArea"
            anchors.fill:parent;anchors.margins:2
            anchors.rightMargin:vertical.reservedExtent+2
            anchors.bottomMargin:horizontal.reservedExtent+2
            clip:true
            Flickable{
                id:canvasViewport
                objectName:"soulWorkspaceViewport"
                anchors.fill:parent;visible:!root.editorOpen
                contentWidth:Math.max(width,960);contentHeight:Math.max(height,720)
                flickableDirection:Flickable.HorizontalAndVerticalFlick
                boundsBehavior:Flickable.StopAtBounds;clip:true
                property bool initialCenterReady:false
                function centerOnce(){if(initialCenterReady||width<=0||height<=0)return;contentX=Math.max(0,(contentWidth-width)/2);contentY=Math.max(0,(contentHeight-height)/2);initialCenterReady=true;}
                Component.onCompleted:Qt.callLater(centerOnce)
                onWidthChanged:if(!initialCenterReady)Qt.callLater(centerOnce)
                onHeightChanged:if(!initialCenterReady)Qt.callLater(centerOnce)
                // Empty bounded working world, not a fabricated project.
                // Quiet fixed guides make actual panning spatially legible.
                Item{
                    width:canvasViewport.contentWidth;height:canvasViewport.contentHeight
                    Repeater{
                        model:Math.floor(parent.width/96)+1
                        Rectangle{required property int index;x:index*96;y:0;width:1;height:canvasViewport.contentHeight;color:Colors.rose;opacity:.10}
                    }
                    Repeater{
                        model:Math.floor(parent.height/96)+1
                        Rectangle{required property int index;x:0;y:index*96;width:canvasViewport.contentWidth;height:1;color:Colors.magenta;opacity:.10}
                    }
                    Rectangle{objectName:"soulWorkspaceSquare";anchors.centerIn:parent;width:120;height:120;color:Colors.dark;border.width:1;border.color:Colors.white}
                    GohuText{x:6;y:6;text:"0, 0";color:Colors.white;opacity:.48;font.pixelSize:10}
                    GohuText{anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:6
                        text:Math.round(parent.width)+", "+Math.round(parent.height);color:Colors.white;opacity:.48;font.pixelSize:10}
                }
            }
            Loader{
                id:settings
                objectName:"soulSettingsPanel"
                anchors.fill:parent;active:root.editorOpen
                sourceComponent:SoulLayoutEditor{
                    draft:root.draft;externalScrollbars:true
                    onDoneRequested:{root.editorRequested(false);central.forceActiveFocus();}
                }
            }
        }
        readonly property var activeViewport:root.editorOpen?settings.item?.scrollTarget??null:canvasViewport
        NeonScrollBar{
            id:vertical
            objectName:"soulWorkspaceVerticalBar"
            flickable:central.activeViewport;mountingParent:central;geometryHost:central
            orientation:Qt.Vertical;placement:"right"
            boxTopInset:2;boxBottomInset:horizontal.reservedExtent+2
            visibilityMode:root.draft.scrollbarMode("vertical")==="fade"?"reveal":"persistent"
            revealMode:"combined";edgeInset:2
            railColor:Colors.orange;handleColor:Colors.rose;handleBorderColor:Colors.magenta
        }
        NeonScrollBar{
            id:horizontal
            objectName:"soulWorkspaceHorizontalBar"
            flickable:central.activeViewport;mountingParent:central;geometryHost:central
            orientation:Qt.Horizontal;placement:"bottom"
            boxLeftInset:2;boxRightEndInset:vertical.reservedExtent+2
            visibilityMode:root.draft.scrollbarMode("horizontal")==="fade"?"reveal":"persistent"
            revealMode:"combined";edgeInset:2;horizontalWheelMode:"directional"
            railColor:Colors.orange;handleColor:Colors.rose;handleBorderColor:Colors.magenta
        }
    }

}
