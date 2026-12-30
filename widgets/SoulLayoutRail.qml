import QtQuick
import "../components"
import "SoulToolPacking.js" as Packing

Item {
    id:rail
    objectName:"soulRail_"+railId
    required property string railId
    required property var draft
    property var navigatorViewport:null
    readonly property bool horizontal:draft.rail(railId).horizontal
    readonly property var toolIds:draft.toolsFor(railId)
    property var activeToolIds:[]
    signal toolRequested(string id)
    readonly property bool hasPanes:draft.visiblePanes(railId).length>0
    readonly property bool hasSpecial:railId==="right-outer"&&!horizontal
    readonly property real desiredToolLength:horizontal?toolIds.reduce((sum,id)=>sum+(rail.draft.tool(id).glyph?28:64)+2,0)+4:toolIds.length*26+4
    readonly property real toolLength:toolIds.length===0?0:(hasPanes||hasSpecial)?Math.min(desiredToolLength,(horizontal?width:height)*.45):(horizontal?width:height)
    readonly property int separation:(hasPanes||hasSpecial)&&toolLength>0?3:0
    readonly property real specialStart:toolLength+separation
    readonly property real specialLength:hasSpecial?Math.max(0,Math.min(240,(height-specialStart)*(hasPanes?.32:1))):0
    readonly property real paneStart:specialStart+specialLength+(hasPanes&&specialLength>0?3:0)
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.dark;opacity:.68}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.7}
    Item{
        id:toolbar
        objectName:"soulRailToolbar_"+rail.railId
        width:rail.horizontal?rail.toolLength:rail.width
        height:rail.horizontal?rail.height:rail.toolLength
        visible:rail.toolLength>0
        readonly property int inset:(rail.horizontal?height:width)<20?1:2
        readonly property bool overflow:(rail.horizontal?rail.desiredToolLength-6:rail.toolIds.length*26-2)>(rail.horizontal?width:height)-2*inset
        readonly property bool showGutter:overflow&&(rail.horizontal?height:width)>=16+17+2*inset
    Flickable{
        id:viewport
        anchors.fill:parent;anchors.margins:toolbar.inset
        anchors.bottomMargin:rail.horizontal&&toolbar.showGutter?17+toolbar.inset:toolbar.inset
        anchors.rightMargin:!rail.horizontal&&toolbar.showGutter?17+toolbar.inset:toolbar.inset
        clip:true;boundsBehavior:Flickable.StopAtBounds
        flickableDirection:rail.horizontal?Flickable.HorizontalFlick:Flickable.VerticalFlick
        contentWidth:rail.horizontal?Math.max(width,buttons.width):width
        contentHeight:rail.horizontal?height:Math.max(height,buttons.height)
        interactive:toolbar.overflow
        function reveal(item){
            const q=item.mapToItem(viewport,0,0);
            if(rail.horizontal)contentX=Math.max(0,Math.min(contentWidth-width,contentX+(q.x<0?q.x:q.x+item.width>width?q.x+item.width-width:0)));
            else contentY=Math.max(0,Math.min(contentHeight-height,contentY+(q.y<0?q.y:q.y+item.height>height?q.y+item.height-height:0)));
        }
        Item{
            id:buttons
            width:rail.horizontal?Math.max(0,rail.desiredToolLength-6):viewport.width
            height:rail.horizontal?viewport.height:Math.max(0,rail.toolIds.length*26-2)
            Repeater{
                model:rail.toolIds
                Loader{
                    id:key
                    required property string modelData
                    required property int index
                    x:rail.horizontal?rail.toolIds.slice(0,index).reduce((sum,id)=>sum+(rail.draft.tool(id).glyph?28:64)+2,0):0
                    y:rail.horizontal?0:index*26
                    width:rail.horizontal?(rail.draft.tool(modelData).glyph?28:64):viewport.width
                    height:rail.horizontal?viewport.height:24
                    active:width>=16&&height>=16
                    visible:rail.horizontal?Packing.complete(x,width,viewport.contentX,viewport.width):Packing.complete(y,height,viewport.contentY,viewport.height)
                    sourceComponent:modelData==="help"?helpButton:modeButton
                    Component{
                        id:modeButton
                        ModeButton{
                            id:button
                            objectName:"soulRailTool_"+key.modelData
                            width:key.width;height:key.height
                            textOnly:true;labelFontSize:rail.draft.tool(key.modelData).glyph?16:9
                            labelText:rail.draft.tool(key.modelData).glyph??(rail.horizontal?rail.draft.tool(key.modelData).label:rail.draft.tool(key.modelData).short)
                            selected:rail.activeToolIds.includes(key.modelData)
                            Accessible.name:rail.draft.tool(key.modelData).label
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            onActiveFocusChanged:if(activeFocus)viewport.reveal(button)
                            onTriggered:rail.toolRequested(key.modelData)
                            Keys.onReturnPressed:rail.toolRequested(key.modelData)
                            Keys.onSpacePressed:rail.toolRequested(key.modelData)
                        }
                    }
                    Component{
                        id:helpButton
                        SoulButton{
                            id:help
                            objectName:"soulRailTool_help"
                            width:key.width;height:key.height
                            informationEnabled:false
                            selected:rail.activeToolIds.includes("help")
                            Accessible.name:"Soul Help"
                            activeFocusOnTab:visible&&enabled
                            onActiveFocusChanged:if(activeFocus)viewport.reveal(help)
                            onLeftClicked:rail.toolRequested("help")
                        }
                    }
                }
            }
        }
    }
    NeonScrollBar{
        id:scroll;objectName:"soulRailToolScrollbar_"+rail.railId;flickable:toolbar.showGutter?viewport:null;geometryHost:toolbar;orientation:rail.horizontal?Qt.Horizontal:Qt.Vertical
        handleStyle:"star";starSceneGraphRenderer:true;railWidth:2;edgeInset:1;railColor:Colors.orange;handleColor:Colors.rose
        railGlowEnabled:false;handleGlowEnabled:false
    }
    }
    Loader{
        x:0;y:rail.specialStart;width:rail.width;height:rail.specialLength
        active:rail.hasSpecial&&height>0
        sourceComponent:SoulRightOuterTools{}
    }
    SoulPaneStack{
        railId:rail.railId;draft:rail.draft;horizontal:rail.horizontal;navigatorViewport:rail.navigatorViewport
        x:rail.horizontal?rail.toolLength+rail.separation:0
        y:rail.horizontal?0:rail.paneStart
        width:rail.horizontal?Math.max(0,rail.width-x):rail.width
        height:rail.horizontal?rail.height:Math.max(0,rail.height-y)
        visible:rail.hasPanes&&width>0&&height>0
    }

}
