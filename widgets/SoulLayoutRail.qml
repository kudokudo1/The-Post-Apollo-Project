import QtQuick
import "../components"

Item {
    id:rail
    objectName:"soulRail_"+railId
    required property string railId
    required property var draft
    readonly property bool horizontal:draft.rail(railId).horizontal
    readonly property var toolIds:draft.toolsFor(railId)
    property var activeToolIds:[]
    signal toolRequested(string id)
    readonly property bool hasPanes:draft.visiblePanes(railId).length>0
    readonly property real desiredToolLength:horizontal?toolIds.reduce((sum,id)=>sum+(rail.draft.tool(id).glyph?28:64)+2,0)+4:toolIds.length*26+4
    readonly property real toolLength:toolIds.length===0?0:hasPanes?Math.min(desiredToolLength,(horizontal?width:height)*.45):(horizontal?width:height)
    readonly property int separation:hasPanes&&toolLength>0?3:0
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.dark;opacity:.68}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.7}
    Item{
        id:toolbar
        objectName:"soulRailToolbar_"+rail.railId
        width:rail.horizontal?rail.toolLength:rail.width
        height:rail.horizontal?rail.height:rail.toolLength
        visible:rail.toolLength>0
    Flickable{
        id:viewport
        anchors.fill:parent;anchors.margins:2
        anchors.bottomMargin:rail.horizontal&&scroll.scrollable?scroll.reservedExtent+2:2
        anchors.rightMargin:!rail.horizontal&&scroll.scrollable?scroll.reservedExtent+2:2
        clip:true;boundsBehavior:Flickable.StopAtBounds
        flickableDirection:rail.horizontal?Flickable.HorizontalFlick:Flickable.VerticalFlick
        contentWidth:rail.horizontal?Math.max(width,buttons.implicitWidth):width
        contentHeight:rail.horizontal?height:Math.max(height,buttons.implicitHeight)
        interactive:scroll.scrollable
        function reveal(item){
            const q=item.mapToItem(viewport,0,0);
            if(rail.horizontal)contentX=Math.max(0,Math.min(contentWidth-width,contentX+(q.x<0?q.x:q.x+item.width>width?q.x+item.width-width:0)));
            else contentY=Math.max(0,Math.min(contentHeight-height,contentY+(q.y<0?q.y:q.y+item.height>height?q.y+item.height-height:0)));
        }
        Grid{
            id:buttons
            columns:rail.horizontal?Math.max(1,rail.toolIds.length):1
            spacing:2
            Repeater{
                model:rail.toolIds
                ModeButton{
                    id:button
                    required property string modelData
                    objectName:"soulRailTool_"+modelData
                    width:rail.horizontal?(rail.draft.tool(modelData).glyph?28:64):viewport.width
                    height:rail.horizontal?viewport.height:24
                    visible:width>0&&height>0
                    textOnly:true;labelFontSize:rail.draft.tool(modelData).glyph?16:9
                    labelText:rail.draft.tool(modelData).glyph??(rail.horizontal?rail.draft.tool(modelData).label:rail.draft.tool(modelData).short)
                    selected:rail.activeToolIds.includes(modelData)
                    Accessible.name:rail.draft.tool(modelData).label
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onActiveFocusChanged:if(activeFocus)viewport.reveal(button)
                    onTriggered:rail.toolRequested(modelData)
                    Keys.onReturnPressed:rail.toolRequested(modelData)
                    Keys.onSpacePressed:rail.toolRequested(modelData)
                }
            }
        }
    }
    NeonScrollBar{
        id:scroll;flickable:viewport;geometryHost:toolbar;orientation:rail.horizontal?Qt.Horizontal:Qt.Vertical
        barAreaWidth:6;barHandleWidth:4;railWidth:2;edgeInset:1;railColor:Colors.orange;handleColor:Colors.rose
        railGlowEnabled:false;handleGlowEnabled:false
    }
    }
    SoulPaneStack{
        railId:rail.railId;draft:rail.draft;horizontal:rail.horizontal
        x:rail.horizontal?rail.toolLength+rail.separation:0
        y:rail.horizontal?0:rail.toolLength+rail.separation
        width:rail.horizontal?Math.max(0,rail.width-x):rail.width
        height:rail.horizontal?rail.height:Math.max(0,rail.height-y)
        visible:rail.hasPanes&&width>0&&height>0
    }

}
