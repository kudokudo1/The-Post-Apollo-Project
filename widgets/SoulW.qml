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
    property bool layoutEditorOpen:false
    readonly property alias layoutDraft:layoutDraft
    SoulLayoutDraft{id:layoutDraft}
    property color frameColor:Colors.white
    property real reservedRight:247
    readonly property int gutter:10
    readonly property real outputWidth:screen?screen.width:1440
    readonly property real rightOffset:Math.max(0,Math.min(reservedRight,Math.max(0,outputWidth-340)))
    function toggle(){if(menuOpen)requestClose();else menuOpen=true;}
    function requestClose(){menuOpen=false;layoutEditorOpen=false;}
    implicitWidth:Math.max(1,Math.min(580,outputWidth-rightOffset-12))
    implicitHeight:Math.max(1,Math.min(420,screen?screen.height-165:420))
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
            Row{
                spacing:3
                ActionButton{
                    id:layoutKey;objectName:"soulLayoutButton"
                    implicitWidth:58;implicitHeight:32;width:implicitWidth;height:implicitHeight
                    label:"LAYOUT";accentColor:Colors.yellow;selected:root.layoutEditorOpen
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    Accessible.name:"Configure Soul rails"
                    onLeftClicked:root.layoutEditorOpen=!root.layoutEditorOpen
                }
                ActionButton{
                    id:backKey;objectName:"soulBackButton"
                    implicitWidth:48;implicitHeight:32;width:implicitWidth;height:implicitHeight
                    label:"BACK";accentColor:Colors.yellow;acceptedButtons:Qt.LeftButton
                    keyboardActivationSignal:"leftClicked"
                    Accessible.name:"Back to desktop"
                    onLeftClicked:root.requestClose()
                }
            }
        }
        managedBody:Component{
            SoulWorkspace{
                draft:layoutDraft;editorOpen:root.layoutEditorOpen
                onEditorRequested:on=>root.layoutEditorOpen=on
                onCloseRequested:root.requestClose()
            }
        }
        reloadSupported:false
        currentSize:"compact"
        sizeOptions:[{id:"compact",label:"COMPACT"}]
        soulExplanation:"Soul is an independent Post Apollo instrument. Its local workspace rails and tool placements are configurable."
        prismExplanation:"The full static Soul artwork and flame spectrum identify this instrument."
        onManagedCloseRequested:root.requestClose()
        Keys.onEscapePressed:event=>{if(!panel.dismissMenus()){if(root.layoutEditorOpen)root.layoutEditorOpen=false;else root.requestClose();}event.accepted=true;}
    }
}
