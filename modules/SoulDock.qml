import QtQuick
import "../components"
import "../widgets/SoulInstrumentIdentity.js" as Identity

// An independent Soul instrument launcher, not the contextual information
// button or Projector's existing SOUL documentation page.
Item {
    id: dock
    objectName:"soulDock"
    property bool menuOpen:false
    readonly property alias buttonItem:button
    readonly property bool buttonInteractive:button.interactive
    readonly property color frameColor:Colors.white
    signal toggleRequested()
    width:70;height:70
    activeFocusOnTab:true
    Keys.onReturnPressed:event=>{if(button.interactive)dock.toggleRequested();event.accepted=true;}
    Keys.onSpacePressed:event=>{if(button.interactive)dock.toggleRequested();event.accepted=true;}
    ProjectorButton {
        id:button
        objectName:"postApolloSoulButton"
        x:10;y:10;width:50;height:50
        alternateArtworkSource:Qt.resolvedUrl("../assets/prism/soul-kudo.svg")
        alternateArtworkInset:2
        entryAccessibleName:Identity.title
        Accessible.description:"Open "+Identity.title
        accentColor:Colors.yellow
        selected:dock.menuOpen
        idleBorderColor:Colors.white
        softGlowEnabled:false
        wideGlowEnabled:false
        perimeterGlowEnabled:false
        onLeftClicked:dock.toggleRequested()
    }
    PrismBorderGlow {
        objectName:"soulDockFlameRear"
        anchors.fill:button;z:-2;rearDock:true;flameMode:true
        opacity:dock.menuOpen ? .86 : button.pressed ? .60 : button.hovered ? .50 : .40
    }
    PrismBorderGlow {
        objectName:"soulDockFlameFront"
        anchors.fill:button;z:3;compact:true;flameMode:true
        opacity:dock.menuOpen ? 1 : button.pressed ? .90 : button.hovered ? .80 : .70
    }
}
