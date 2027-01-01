import QtQuick
import QtQuick.Controls as QQC
import "../components"
import "CreationStationPickerIcons.js" as PickerIcons
import "SoulPaneThreeControlStrip.js" as Strip

// One pinned mode-specific control band. Only the current mode
// owns its actual interactive controls; no simultaneous hidden targets.
Item {
    id:root
    objectName:"soulPane3ControlStrip"
    required property var draft
    property var paletteProof:null
    property int mode:1
    property bool verticalOverflow:false
    signal verticalWheelRequested(real delta)
    readonly property int gap:2
    readonly property var plan:Strip.plan(width,gap)
    readonly property real rowHeight:plan.rowHeight
    readonly property real actualCell:plan.cell
    readonly property real shapeAreaWidth:plan.shapeWidth
    implicitHeight:plan.height
    Loader {
        anchors.fill:parent
        sourceComponent:root.mode===1?shapeComponent:hueComponent
    }
    Component {
        id:shapeComponent
        Flickable {
            id:shapeView
            objectName:"soulPane3ShapeViewport"
            x:0;y:0
            width:root.shapeAreaWidth;height:root.rowHeight
            contentWidth:Math.max(width,shapes.width);contentHeight:height
            flickableDirection:Flickable.HorizontalFlick;boundsBehavior:Flickable.StopAtBounds
            readonly property bool horizontalOverflow:contentWidth>width+.1
            interactive:horizontalOverflow&&!root.verticalOverflow;clip:horizontalOverflow
            function scrollShapes(delta){
                if(delta)contentX=Math.max(0,Math.min(contentWidth-width,contentX+(delta<0?1:-1)*(root.actualCell+root.gap)));
            }
            WheelHandler{
                target:null;orientation:Qt.Horizontal;enabled:shapeView.horizontalOverflow;blocking:false
                onWheel:event=>{const dx=event.angleDelta.x||event.pixelDelta.x;if(dx){shapeView.scrollShapes(dx);event.accepted=true;}else event.accepted=false;}
            }
            WheelHandler{
                // In a genuinely short pane, vertical wheel events belong
                // to the outer viewport; horizontal drag/wheel stays local.
                target:null;orientation:Qt.Vertical;enabled:shapeView.horizontalOverflow&&!root.verticalOverflow;blocking:true
                onWheel:event=>{shapeView.scrollShapes(event.angleDelta.y||event.pixelDelta.y);event.accepted=true;}
            }
            DragHandler{
                // The horizontal strip still supports actual drag when the
                // containing pane owns vertical Flickable arbitration.
                target:null;enabled:shapeView.horizontalOverflow&&root.verticalOverflow
                xAxis.enabled:true;yAxis.enabled:false
                property real opening:0
                onActiveChanged:if(active)opening=shapeView.contentX
                onActiveTranslationChanged:if(active)shapeView.contentX=Math.max(0,Math.min(shapeView.contentWidth-shapeView.width,opening-activeTranslation.x))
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
                width:root.actualCell;height:root.rowHeight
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
                        width:Math.max(6,Math.min(16,button.width-4,button.height-4));height:width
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
                onActiveFocusChanged:if(activeFocus&&shapeView.horizontalOverflow){if(x<shapeView.contentX)shapeView.contentX=x;else if(x+width>shapeView.contentX+shapeView.width)shapeView.contentX=x+width-shapeView.width;}
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Accessible.name:modelData.label+" HSV field"
                onWheel:event=>{
                    const dx=event.angleDelta.x||event.pixelDelta.x,dy=event.angleDelta.y||event.pixelDelta.y;
                    if(dx&&shapeView.horizontalOverflow){shapeView.scrollShapes(dx);event.accepted=true;}
                    else if(dy&&root.verticalOverflow){root.verticalWheelRequested(dy);event.accepted=true;}
                    else if(dy&&shapeView.horizontalOverflow){shapeView.scrollShapes(dy);event.accepted=true;}
                    else event.accepted=false;
                }
                onTriggered:root.draft.selectShape(modelData.id)
                Keys.onReturnPressed:root.draft.selectShape(modelData.id)
                Keys.onSpacePressed:root.draft.selectShape(modelData.id)
            }
        }
            }
        }
    }
    Component {
        id:hueComponent
        SoulP3ChannelRow {
            objectName:"soulPane3SliderRow_h"
            draft:root.draft;paletteProof:root.paletteProof;hueStrip:true;modelData:({id:"h",label:"Hue",max:359})
            width:root.width;height:root.rowHeight
        }
    }
}
