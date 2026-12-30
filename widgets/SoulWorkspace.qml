import QtQuick
import "../components"

Item {
    id:root
    objectName:"soulWorkspace"
    required property var draft
    required property bool editorOpen
    signal editorRequested(bool on)
    signal closeRequested()
    readonly property int gap:3
    function raw(id){return draft.visibleRail(id)?draft.extent(id):0;}
    function gapFor(size){return size>0?gap:0;}
    readonly property real topFactor:Math.min(1,height*.42/Math.max(1,raw("upper-1")+raw("upper-2")))
    readonly property real upper1:Math.floor(raw("upper-1")*topFactor)
    readonly property real upper2:Math.floor(raw("upper-2")*topFactor)
    readonly property real verticalStart:upper1+gapFor(upper1)+upper2+gapFor(upper2)
    readonly property real bodyHeight:Math.max(0,height-verticalStart)
    readonly property real sideFactor:Math.min(1,width*.48/Math.max(1,raw("left-outer")+raw("left-inner")+raw("right-inner")+raw("right-outer")))
    readonly property real lo:Math.floor(raw("left-outer")*sideFactor)
    readonly property real li:Math.floor(raw("left-inner")*sideFactor)
    readonly property real ri:Math.floor(raw("right-inner")*sideFactor)
    readonly property real ro:Math.floor(raw("right-outer")*sideFactor)
    readonly property real leftInset:lo+gapFor(lo)+li+gapFor(li)
    readonly property real rightInset:ro+gapFor(ro)+ri+gapFor(ri)
    function invoke(id){
        if(id==="layout")editorRequested(!editorOpen);
        else if(id==="back")closeRequested();
        else if(id==="workspace"){editorRequested(false);central.forceActiveFocus();}
        else if(id==="show-all")draft.showAll();
    }
    SoulLayoutRail{
        railId:"upper-1";draft:root.draft;x:0;y:0;width:root.width;height:root.upper1;visible:height>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        railId:"upper-2";draft:root.draft;x:0;y:root.upper1+root.gapFor(root.upper1);width:root.width;height:root.upper2;visible:height>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        railId:"left-outer";draft:root.draft;x:0;y:root.verticalStart;width:root.lo;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        railId:"left-inner";draft:root.draft;x:root.lo+root.gapFor(root.lo);y:root.verticalStart;width:root.li;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        railId:"right-outer";draft:root.draft;x:root.width-root.ro;y:root.verticalStart;width:root.ro;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        railId:"right-inner";draft:root.draft;x:root.width-root.ro-root.gapFor(root.ro)-root.ri;y:root.verticalStart;width:root.ri;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    FocusScope{
        id:central
        objectName:"soulCentralWorkspace"
        x:root.leftInset;y:root.verticalStart;width:Math.max(0,root.width-root.leftInset-root.rightInset);height:root.bodyHeight
        clip:true;activeFocusOnTab:true
        Rectangle{anchors.fill:parent;color:Colors.black;opacity:.30}
        PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.48}
        Loader{
            anchors.fill:parent;active:root.editorOpen
            sourceComponent:SoulLayoutEditor{
                draft:root.draft
                onDoneRequested:{root.editorRequested(false);central.forceActiveFocus();}
            }
        }
    }
}
