import QtQuick
import "../components"

// One inset contextual menu chassis for Soul. Navigation is pinned outside
// each independent body viewport; content may use its own bounded sections.
Item {
    id: frame
    objectName:"soulMenuFrame"
    property string title: ""
    property string headingObjectName: "soulMenuHeading"
    property string backObjectName: "soulMenuBack"
    signal backRequested()
    readonly property alias bodyHost: body
    readonly property alias backButton: back
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:1}
    Row {
        id:header
        anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top
        anchors.margins:5;height:24;spacing:3
        SoulMenuHashText{
            objectName:frame.headingObjectName
            width:Math.max(0,parent.width-back.width-parent.spacing);height:parent.height
            text:frame.title;color:Colors.white;contextColor:Colors.orange;font.pixelSize:11
            verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight
        }
        // The owner dismisses this menu, not its document or the whole
        // Engine. Syntagma icon grammar §8.1: red exit-action family;
        // canonical non-destructive X dagger, never a generic BACK face.
        CrossCloseButton {
            id:back
            objectName:frame.backObjectName
            height:parent.height;width:height*17/16
            activeFocusOnTab:true;keyboardSelected:activeFocus
            onCloseRequested:frame.backRequested()
            Keys.onReturnPressed:event=>{frame.backRequested();event.accepted=true;}
            Keys.onSpacePressed:event=>{frame.backRequested();event.accepted=true;}
        }
    }
    Rectangle {
        anchors.top:header.bottom; anchors.topMargin:3
        anchors.left:header.left; anchors.right:header.right
        height:1;color:Colors.orange;opacity:.65
        HaloGlow{anchors.fill:parent;z:-1;spread:1;blur:2;baseOpacity:.28;glowStrength:.35;color:Colors.orange}
    }
    Item {
        id:body
        objectName:"soulMenuBody"
        anchors.left:parent.left;anchors.right:parent.right
        anchors.top:header.bottom;anchors.bottom:parent.bottom
        anchors.margins:5;anchors.topMargin:8
        // Keep the standard close glow inside the outer inset chassis.
        // Individual scrolling bodies still own their content clipping.
        clip:false
    }
}
