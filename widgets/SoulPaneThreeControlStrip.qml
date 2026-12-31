import QtQuick
import QtQuick.Controls as QQC
import "../components"
import "CreationStationPickerIcons.js" as PickerIcons
import "SoulPaneThreeControlStrip.js" as Strip

// Persistent shared bottom controls. Shape selection and Hue remain real
// across both Wheel and Slider; only their arrangement responds to width.
Item {
    id:root
    objectName:"soulPane3ControlStrip"
    required property var draft
    readonly property int gap:2
    readonly property var plan:Strip.plan(width,gap)
    readonly property bool inline:plan.inline
    readonly property real rowHeight:plan.rowHeight
    readonly property real actualCell:plan.cell
    readonly property real shapeAreaWidth:plan.shapeWidth
    implicitHeight:plan.height
        Flickable {
            id:shapeView
            objectName:"soulPane3ShapeViewport"
            x:0;y:0
            width:root.shapeAreaWidth;height:root.rowHeight
            contentWidth:Math.max(width,shapes.width);contentHeight:height
            flickableDirection:Flickable.HorizontalFlick;boundsBehavior:Flickable.StopAtBounds
            interactive:contentWidth>width;clip:interactive
            WheelHandler{
                target:null;enabled:shapeView.interactive;blocking:true
                onWheel:event=>{const d=event.angleDelta.x||event.angleDelta.y||event.pixelDelta.x||event.pixelDelta.y;
                    if(d)shapeView.contentX=Math.max(0,Math.min(shapeView.contentWidth-shapeView.width,shapeView.contentX+(d<0?1:-1)*(root.actualCell+root.gap)));
                    event.accepted=true;}
            }
            Grid {
                id:shapes
                objectName:"soulPane3PickerShapeRail"
                x:Math.max(0,(shapeView.width-width)/2);y:(shapeView.height-height)/2
                columns:4;spacing:root.gap
        Repeater {
            model:[{id:"star",label:"Star"},{id:"square",label:"Square"},{id:"triangle",label:"Triangle"},{id:"circle",label:"Circle"}]
            ModeButton {
                id: button
                required property var modelData
                objectName:"soulPane3PickerShape_"+modelData.id
                width:root.actualCell;height:width
                customArtwork:true
                customPrimaryGlowSource:icon
                primaryGlowHost:slot
                labelGlowEnabled:false
                bordered:false
                labelText:modelData.label
                Item {
                    id:slot;anchors.fill:parent
                    Image {
                        id:icon
                        objectName:"soulPane3PickerIcon_"+button.modelData.id
                        width:Math.max(6,Math.min(16,button.width-4));height:width
                        anchors.centerIn:parent
                        sourceSize:Qt.size(16,16)
                        smooth:false
                        source:"data:image/svg+xml;base64,"+Qt.btoa(PickerIcons.svg(button.modelData.id,String(button.primaryColor)))
                    }
                }
                QQC.ToolTip.visible:pointerInside&&!pressed
                QQC.ToolTip.delay:650
                QQC.ToolTip.text:modelData.label
                selected:root.draft.pickerShape===modelData.id
                activeFocusOnTab:visible&&enabled
                onActiveFocusChanged:if(activeFocus&&shapeView.interactive){if(x<shapeView.contentX)shapeView.contentX=x;else if(x+width>shapeView.contentX+shapeView.width)shapeView.contentX=x+width-shapeView.width;}
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Accessible.name:modelData.label+" HSV field"
                onTriggered:root.draft.selectShape(modelData.id)
                Keys.onReturnPressed:root.draft.selectShape(modelData.id)
                Keys.onSpacePressed:root.draft.selectShape(modelData.id)
            }
        }
            }
        }
    SoulP3ChannelRow {
        objectName:"soulPane3SliderRow_h"
        draft:root.draft;hueStrip:true;modelData:({id:"h",label:"Hue",max:359})
        x:root.inline?root.shapeAreaWidth+root.gap:0
        y:root.inline?0:root.rowHeight+root.gap
        width:Math.max(0,root.width-x)
        height:root.inline?root.rowHeight:24
    }
}
