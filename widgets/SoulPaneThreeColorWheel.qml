import QtQuick
import QtQuick.Controls as QQC
import "../components"
import "CreationStationPickerIcons.js" as PickerIcons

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
    readonly property real buttonSize:Math.max(0,Math.min(24,(width-gap)/2))
    readonly property int columns:width>=4*18+3*gap?4:2
    readonly property int rows:Math.ceil(4/columns)
    // The shared footer can leave a compact well. Reduce both shape rows
    // together before suppressing the rail; retain at least a 12px wheel.
    readonly property real actualCell:Math.max(0,Math.min(buttonSize,(width-(columns-1)*gap)/columns,
        (height-footer.height-12-rows*gap)/rows))
    readonly property real railHeight:Math.ceil(4/columns)*actualCell+(Math.ceil(4/columns)-1)*gap
    readonly property bool showRail:actualCell>=8&&height+.01>=railHeight+12+footer.height
    readonly property real footerHeight:footer.height+(showRail?railHeight+gap:0)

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
    Grid {
        id: shapes
        objectName:"soulPane3PickerShapeRail"
        anchors.bottom:footer.top;anchors.bottomMargin:root.gap
        x:Math.max(0,(parent.width-width)/2)
        columns:root.columns;spacing:root.gap
        visible:root.showRail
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
                keyboardActive:activeFocus;keyboardSelected:activeFocus
                Accessible.name:modelData.label+" HSV field"
                onTriggered:root.draft.selectShape(modelData.id)
                Keys.onReturnPressed:root.draft.selectShape(modelData.id)
                Keys.onSpacePressed:root.draft.selectShape(modelData.id)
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
