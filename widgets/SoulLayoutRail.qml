import QtQuick
import "../components"

Item {
    id:rail
    objectName:"soulRail_"+railId
    required property string railId
    required property var draft
    readonly property bool horizontal:draft.rail(railId).horizontal
    readonly property var toolIds:draft.toolsFor(railId)
    property string activeToolId:""
    signal toolRequested(string id)
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.dark;opacity:.68}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.7}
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
                    width:rail.horizontal?(modelData==="settings"?28:64):viewport.width
                    height:rail.horizontal?viewport.height:24
                    visible:width>0&&height>0
                    textOnly:true;labelFontSize:modelData==="settings"?16:9
                    labelText:rail.draft.tool(modelData).glyph??(rail.horizontal?rail.draft.tool(modelData).label:rail.draft.tool(modelData).short)
                    selected:rail.activeToolId===modelData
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
        id:scroll;flickable:viewport;geometryHost:rail;orientation:rail.horizontal?Qt.Horizontal:Qt.Vertical
        barAreaWidth:6;barHandleWidth:4;railWidth:2;edgeInset:1;railColor:Colors.orange;handleColor:Colors.rose
        railGlowEnabled:false;handleGlowEnabled:false
    }
}
