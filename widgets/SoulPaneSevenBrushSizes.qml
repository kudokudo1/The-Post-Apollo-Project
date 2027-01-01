import QtQuick
import QtQuick.Controls as Controls
import "../components"

// Independent pane, same active-tool width owner as the faders and drawing.
// Values not admitted by the current tool/engine remain visible but inert.
Item{
    id:root
    objectName:"soulPane7BrushSizes"
    required property var draft
    clip:true
    readonly property Item placementTitle:heading.visible?heading:null
    // Compact rail keeps a real scrollbar without taking a full cell.
    readonly property int gutter:width>=53?17:11
    readonly property int minimumCell:22
    readonly property int gripNatural:12
    readonly property int gap:2
    readonly property int rowHeight:20
    function geometry(w,count=draft.brushSizePresets.length){
        const columns=Math.max(1,Math.floor((w+gap)/42));
        return {columns:columns,cell:Math.max(0,(w-(columns-1)*gap)/columns),height:Math.max(0,Math.ceil(count/columns)*(rowHeight+gap)-gap)};
    }
    // A mode-less pane has no separate header. Keep the placement star
    // top-left in a narrow grip rail, but use ONE numeric grid for every row.
    // Reserve scrollbar space once, including for the fixed first row.
    readonly property real ungutteredGrip:Math.max(1,Math.min(gripNatural,width-gap-minimumCell))
    readonly property var fullPlan:geometry(Math.max(0,width-ungutteredGrip-gap))
    readonly property bool reserve:fullPlan.height>height&&width>=gutter+gap+8+minimumCell
    readonly property real gripWidth:reserve?Math.max(1,Math.min(gripNatural,width-gutter-gap-minimumCell)):ungutteredGrip
    readonly property real numericWidth:Math.max(0,width-gripWidth-gap-(reserve?gutter:0))
    readonly property var gridPlan:geometry(numericWidth)
    readonly property int firstCount:Math.min(draft.brushSizePresets.length,gridPlan.columns)
    readonly property int remainingCount:draft.brushSizePresets.length-firstCount
    readonly property var plan:geometry(numericWidth,remainingCount)
    Item {
        id:topRow;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        anchors.rightMargin:root.reserve?root.gutter:0
        height:Math.min(root.rowHeight,root.height)
        SoulPanePlacementGlyph{
            id:heading;objectName:"soulPane7Heading";paneId:7;anchors.top:parent.top;anchors.left:parent.left
            width:root.gripWidth;height:parent.height
        }
        Row{
            id:firstRow;anchors.top:parent.top;anchors.left:heading.right;anchors.leftMargin:root.gap;anchors.right:parent.right
            height:parent.height;spacing:root.gap
            Repeater{model:root.draft.brushSizePresets.slice(0,root.firstCount);delegate:presetButton}
        }
    }
    Flickable{
        id:view;objectName:"soulPane7BrushViewport"
        anchors.top:topRow.bottom;anchors.topMargin:root.gap;anchors.left:parent.left;anchors.leftMargin:root.gripWidth+root.gap;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.rightMargin:root.reserve?root.gutter:0
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick;contentWidth:width;contentHeight:root.plan.height;interactive:contentHeight>height
        function reveal(item){if(item.parent===firstRow){contentY=0;return;}const p=item.mapToItem(contentItem,0,0);contentY=Math.max(0,Math.min(contentHeight-height,p.y<contentY?p.y:p.y+item.height>contentY+height?p.y+item.height-height:contentY));}
        Grid{
            width:view.width;columns:root.plan.columns;spacing:root.gap
            Repeater{model:root.draft.brushSizePresets.slice(root.firstCount);delegate:presetButton}
        }
    }
    Component{
        id:presetButton
        ModeButton{
            id:button;required property real modelData
            objectName:"soulBrushSizePreset_"+String(modelData).replace(".","_")
            width:root.gridPlan.cell
            height:parent===firstRow?firstRow.height:root.rowHeight;visible:width>=22
            readonly property bool admitted:root.draft.canBrushSize(root.draft.activeStrokeKey,modelData)
            textOnly:true;bordered:true;labelFontSize:width<33?8:10;labelText:String(modelData)
            selected:admitted&&root.draft.activeStroke.thickness===modelData
            interactive:admitted;opacity:admitted?1:.32
            activeFocusOnTab:visible&&admitted;keyboardActive:activeFocus;keyboardSelected:activeFocus
            Accessible.name:String(modelData)+" pixel brush size"+(admitted?"":" unavailable for current tool")
            Controls.ToolTip.visible:hovered&&!pressed;Controls.ToolTip.text:admitted?String(modelData)+" PX":"NOT SUPPORTED BY CURRENT TOOL"
            onTriggered:root.draft.chooseBrushSize(modelData)
            onWheel:wheel=>bar.handleWheel(wheel)
            onActiveFocusChanged:if(activeFocus)view.reveal(button)
            Keys.onReturnPressed:if(admitted)root.draft.chooseBrushSize(modelData)
            Keys.onSpacePressed:if(admitted)root.draft.chooseBrushSize(modelData)
        }
    }
    // This right gutter is reserved by BOTH the fixed top row and the
    // scrolling grid. Give the shared rail that exact full-height geometry,
    // not a sibling box whose header inference intentionally trims the top row.
    Item {
        id:railHost;anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.right:parent.right
        width:root.reserve?root.gutter:0
    }
    NeonScrollBar{
        id:bar;objectName:"soulPane7BrushScrollbar";flickable:view;geometryHost:railHost;mountingParent:railHost;visible:root.reserve
        boxTopInset:0;boxBottomInset:0
        handleStyle:"star";starSceneGraphRenderer:true;starAreaWidth:root.gutter-1;starHandleSize:Math.min(14,starAreaWidth-2);edgeInset:1;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
    }
}
