import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulTransparencyPaint.js" as Guide

// Session-local recent inks. One shared SoulColorDraft, no palette or artwork writes.
Item {
    id: root
    objectName:"soulPane4ColorHistory"
    required property var draft
    property var paletteProof:null
    clip:true
    readonly property int gutter:17
    readonly property int gap:2
    function geometry(w){
        const columns=Math.max(1,Math.floor((w+gap)/20));
        const cell=Math.max(0,Math.min(24,Math.floor((w-(columns-1)*gap)/columns)));
        return {columns:columns,cell:cell,height:Math.max(0,Math.ceil(draft.colorHistory.length/columns)*(cell+gap)-gap)};
    }
    readonly property var fullPlan:geometry(width)
    readonly property bool reserve:fullPlan.height>height&&width>=gutter+16
    readonly property var plan:reserve?geometry(width-gutter):fullPlan
    Flickable {
        id:view
        objectName:"soulColorHistoryViewport"
        anchors.fill:parent;anchors.rightMargin:root.reserve?root.gutter:0
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:root.plan.height;interactive:contentHeight>height
        Grid{
            width:view.width;columns:root.plan.columns;spacing:root.gap
            Repeater{
                model:root.draft.colorHistory
                ActionButton{
                    id:chip
                    required property int index
                    required property var modelData
                    objectName:"soulColorHistoryChip_"+index
                    width:root.plan.cell;height:width;visible:width>=12
                    readonly property color ink:modelData.alpha===0?Colors.dark:(root.paletteProof?.color(modelData.hex)??modelData.hex)
                    idleFillColor:ink;hoverFillColor:ink;pressedFillColor:ink;selectedFillColor:ink
                    idleBorderColor:Colors.white;idleBorderWidth:1
                    selectedBorderColor:Colors.magenta;selectedBorderWidth:1
                    softGlowEnabled:true;perimeterGlowEnabled:true;washSafePerimeter:true
                    wideGlowEnabled:false;softGlowIdleOpacity:0;softGlowSpread:2
                    label:"";showLabel:false;accentColor:Colors.white
                    selected:modelData.alpha===root.draft.selectedAlpha&&(modelData.alpha===0||modelData.hex===root.draft.selectedHex)
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    Accessible.name:modelData.alpha===0?"Recall transparent ink":"Recall "+modelData.hex
                    Controls.ToolTip.visible:chip.hovered&&!chip.pressed
                    Controls.ToolTip.text:modelData.alpha===0?"TRANSPARENT":modelData.hex
                    onLeftClicked:root.draft.recallColor(modelData)
                    onWheel:wheel=>bar.handleWheel(wheel)
                    activeFocusOnTab:visible&&enabled
                    Canvas{
                        anchors.fill:parent;anchors.margins:2;visible:chip.modelData.alpha===0
                        renderTarget:Canvas.Image
                        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
                        onPaint:if(width>0&&height>0)Guide.paint(getContext("2d"),width,height,.4,1,{mode:"checker"},[],0,0,width,height,4,0,true)
                    }
                }
            }
        }
        GohuText{
            anchors.fill:parent;anchors.margins:2;visible:root.draft.colorHistory.length===0
            text:"No recent colors";color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap
        }
    }
    NeonScrollBar{
        id:bar;objectName:"soulColorHistoryScrollbar";flickable:view;geometryHost:root;visible:root.reserve
        handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
        railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
    }
}
