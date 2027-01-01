import QtQuick
import "../components"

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
    readonly property real footerHeight:footer.height+standaloneStrip.height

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
        colorFieldEffect:root.guideViewport?.paletteProof?.displayTexture?proofEffect:null
        anchors.horizontalCenter:parent.horizontalCenter
        anchors.top:parent.top
        width:Math.max(0,Math.min(parent.width,parent.height-root.footerHeight))
        height:width
        visible:width>=10
    }
    Component{id:proofEffect;SoulColorProofEffect{lut:root.guideViewport?.paletteProof?.displayTexture??null}}
    Loader {
        id:standaloneStrip;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:footer.top
        active:root.standaloneFooter;visible:active
        sourceComponent:SoulPaneThreeControlStrip{draft:root.draft;mode:1;paletteProof:root.guideViewport?.paletteProof??null}
        height:item?.implicitHeight??0
    }
    Loader{
        id:footer;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        active:root.standaloneFooter;height:item?.implicitHeight??0;visible:active
        sourceComponent:SoulPaneThreeInkFooter{availableHeight:root.height
        draft:root.draft;guideViewport:root.guideViewport
    }
    }
}
