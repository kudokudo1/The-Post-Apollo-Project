import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// A separate presentation owner. No operational tools, shared Projector
// navigation, cursor installation, audio, or storage authority is implied.
PanelWindow {
    id:root
    objectName:"soulWindow"
    property bool menuOpen:false
    property color frameColor:Colors.white
    property real reservedRight:247
    readonly property int gutter:10
    readonly property real outputWidth:screen?screen.width:1440
    readonly property real rightOffset:Math.max(0,Math.min(reservedRight,Math.max(0,outputWidth-340)))
    function toggle(){menuOpen=!menuOpen;}
    function requestClose(){menuOpen=false;}
    implicitWidth:Math.max(1,Math.min(440,outputWidth-rightOffset-12))
    implicitHeight:Math.max(1,Math.min(260,screen?screen.height-165:260))
    anchors{bottom:true;right:true}
    margins{bottom:80;right:root.rightOffset}
    exclusiveZone:0
    WlrLayershell.layer:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:menuOpen?WlrKeyboardFocus.OnDemand:WlrKeyboardFocus.None
    focusable:menuOpen
    color:"transparent"
    surfaceFormat.opaque:false
    visible:true
    mask:Region{
        x:panel.x;y:panel.y
        width:root.menuOpen?panel.width:0
        height:root.menuOpen?panel.height:0
    }
    ProjectorPanelFrame{
        id:panel
        objectName:"soulWidgetFrame"
        anchors.fill:parent;anchors.margins:root.gutter
        visible:root.menuOpen
        focus:root.menuOpen
        flameSpectrum:true
        fillColor:Colors.black
        fillOpacity:.95
        borderColor:root.frameColor
        clipContent:true
        managed:true
        managedInteriorGlowEnabled:true
        widgetName:"SOUL"
        managedHeadingColor:root.frameColor
        managedDividerColor:root.frameColor
        managedHeaderTitle:Component{
            Item{
                PrismTextGlow{objectName:"soulHeadingFlame";labelItem:title;flameMode:true}
                GohuText{id:title;objectName:"soulHeading";anchors.fill:parent;text:"SOUL //";font.pixelSize:17;font.bold:true
                    verticalAlignment:Text.AlignVCenter;color:root.frameColor;elide:Text.ElideRight}
            }
        }
        managedHeaderExtras:Component{
            ActionButton{
                objectName:"soulBackButton"
                implicitWidth:48;implicitHeight:32;width:implicitWidth;height:implicitHeight
                label:"BACK";accentColor:Colors.yellow;acceptedButtons:Qt.LeftButton
                keyboardActivationSignal:"leftClicked"
                Accessible.name:"Back to desktop"
                onLeftClicked:root.requestClose()
            }
        }
        reloadSupported:false
        currentSize:"compact"
        sizeOptions:[{id:"compact",label:"COMPACT"}]
        soulExplanation:"Soul is an independent Post Apollo instrument. Its workspace is currently blank."
        prismExplanation:"The full static Soul artwork and flame spectrum identify this instrument."
        onManagedCloseRequested:root.requestClose()
        Keys.onEscapePressed:event=>{if(!panel.dismissMenus())root.requestClose();event.accepted=true;}
    }
}
