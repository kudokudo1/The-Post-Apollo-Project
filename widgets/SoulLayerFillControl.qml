import QtQuick
import QtQuick.Controls as Controls
import "../components"

// Same STEP release-commit model as the existing layer Opacity fader,
// with a distinctly named source-pigment owner and the same visible track.
Item{
    id:root
    required property int value
    required property bool available
    required property string targetKey
    property Component trackPaint:null
    signal valueRequested(int value)
    readonly property bool inline:width>=86
    height:inline?24:38
    readonly property int shown:slider.stepPreviewActive?Math.round(slider.pendingStepValue):value
    GohuText{
        id:label;text:"FILL";font.pixelSize:8;color:Colors.white
        width:root.inline?23:Math.max(0,root.width-readback.width-arrows.width-2);height:root.inline?root.height:14;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight
    }
    GohuText{
        id:readback;objectName:"soulPane6FillReadback";anchors.right:arrows.left;anchors.rightMargin:1
        width:Math.min(24,parent.width*.32);height:root.inline?root.height:14;text:root.available?root.shown+"%":"—"
        font.pixelSize:8;color:Colors.white;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignHCenter
        WheelHandler{target:null;blocking:true;enabled:root.available&&!slider.stepGestureActive;onWheel:event=>{const d=event.angleDelta.y||event.pixelDelta.y;if(d)root.valueRequested(Math.max(0,Math.min(100,root.value+(d>0?1:-1))));event.accepted=!!d;}}
    }
    SelectorSlider{
        id:slider;objectName:"soulPane6FillSlider"
        x:root.inline?label.width+1:0;y:root.inline?1:14
        width:Math.max(0,root.inline?root.width-x-readback.width-arrows.width-3:root.width-arrows.width-1);height:22
        visible:width>=12
        selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:0;horizontalHandlePaintWidthScale:.45;showIndexReadout:false
        responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
        minimumValue:0;maximumValue:100;valueStep:1;currentValue:root.value
        horizontalTrackPaint:root.trackPaint
        enabledSlider:root.available;opacity:enabledSlider?1:.34
        Accessible.name:"Layer Fill";Accessible.description:"Source pigment opacity; layer style effects remain visible"
        onValueRequested:value=>root.valueRequested(Math.round(value))
    }
    Column{
        id:arrows;anchors.right:parent.right
        y:root.inline?(root.height-height)/2:14
        width:Math.min(12,Math.max(8,root.width*.18));spacing:1
        Repeater{
            model:["▲","▼"]
            ModeButton{
                required property int index
                required property string modelData
                objectName:"soulPane6FillArrow_"+(index===0?"up":"down")
                width:arrows.width;height:11;textOnly:true;bordered:false;labelFontSize:8;labelText:modelData
                Accessible.name:index===0?"Increase Pane 6 Fill":"Decrease Pane 6 Fill"
                enabled:root.available&&(index===0?root.value<100:root.value>0);opacity:enabled?1:.34
                onTriggered:root.valueRequested(root.value+(index===0?1:-1))
            }
        }
    }
    onTargetKeyChanged:if(slider.stepGestureActive)slider.cancelStepPreview()
    Controls.ToolTip.visible:tip.hovered
    Controls.ToolTip.text:available?"Fill affects pigment, not layer effects":"Fill requires unlocked artwork; unavailable for folders, adjustments, guides and CMYK"
    Controls.ToolTip.delay:650
    HoverHandler{id:tip}
}
