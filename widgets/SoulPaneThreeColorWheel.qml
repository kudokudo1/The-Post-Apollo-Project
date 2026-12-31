import QtQuick
import QtQuick.Controls as QQC
import "../components"
import "CreationStationPickerIcons.js" as PickerIcons
import "SoulPaneThreeControlStrip.js" as Strip

// Same actual Canvas hue/SV renderer, pointer geometry, curved solar star
// and ModeButton vector treatment as Creation Station. Ink belongs to Soul.
Item {
    id: root
    objectName: "soulPane3ColorWheel"
    required property var draft
    property var guideViewport:null
    property bool standaloneFooter:true
    readonly property var backdropHole:wheel.visible?({x:0,y:wheel.y,width:root.width,height:wheel.height,ellipse:false}):null
    clip:true
    readonly property int gap:2
    readonly property real stripHeight:Strip.heightFor(height-footer.height)
    readonly property bool showRail:stripHeight>0
    readonly property real actualCell:Strip.shapeCell(width,stripHeight,gap)
    readonly property real footerHeight:footer.height+(showRail?stripHeight+gap:0)

    // The entire rectangular picker well, including the margins around
    // the wheel, sits at the same backing depth as the workspace.
    SoulWorkspaceRecess {
        objectName:"soulPane3WheelWell"
        anchors.left:parent.left;anchors.right:parent.right;anchors.top:wheel.top
        height:wheel.height
        visible:wheel.visible
        enabled:false
    }
    CreationStationColorWheel {
        id: wheel
        objectName:"soulPane3HsvWheel"
        draft:root.draft
        anchors.horizontalCenter:parent.horizontalCenter
        anchors.top:parent.top
        width:Math.max(0,Math.min(parent.width,parent.height-root.footerHeight))
        height:width
        visible:width>=10
    }
    Item {
        id:strip
        objectName:"soulPane3ControlStrip"
        anchors.left:parent.left;anchors.right:parent.right
        anchors.bottom:footer.top
        height:root.stripHeight;visible:root.showRail
        Flickable {
            id:shapeView
            anchors.fill:parent
            contentWidth:Math.max(width,shapes.width);contentHeight:height
            flickableDirection:Flickable.HorizontalFlick;boundsBehavior:Flickable.StopAtBounds
            interactive:contentWidth>width;clip:interactive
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
    }
    Loader{
        id:footer;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        active:root.standaloneFooter;height:item?.implicitHeight??0;visible:active
        sourceComponent:SoulPaneThreeInkFooter{availableHeight:root.height
        draft:root.draft;guideViewport:root.guideViewport
    }
    }
}
