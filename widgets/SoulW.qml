import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "SoulInstrumentIdentity.js" as Identity
import "../services/tesseract/ResizeCurve.js" as ResizeCurve

// A separate presentation owner. No operational tools, shared Projector
// navigation, cursor installation, audio, or storage authority is implied.
PanelWindow {
    id:root
    objectName:"soulWindow"
    property bool menuOpen:false
    property bool settingsOpen:false
    property bool artboardOpen:false
    property bool helpOpen:false
    readonly property alias artboardDraft:artboardDraft
    SoulArtboardDraft{id:artboardDraft}
    readonly property alias canvasArchive:canvasArchive
    SoulCanvasArchiveReader{id:canvasArchive;doc:artboardDraft}
    readonly property alias layoutDraft:layoutDraft
    SoulLayoutDraft{id:layoutDraft}
    readonly property alias layoutPreferences:layoutPreferences
    SoulLayoutPreferences{id:layoutPreferences;draft:layoutDraft}
    property color frameColor:Colors.white
    property real reservedRight:247
    // Exact GitW physical size family, independent Soul owner and anchors.
    // The source parity fixture witnesses all four Git stops. Nothing here
    // reads or writes Git geometry, saved state, or its current size.
    property int sizeTick:33
    readonly property int resizeLevel:sizeTick===100?3:sizeTick>=67?2:sizeTick>=33?1:0
    readonly property var resizeSteps:[
        {width:1000,height:720},{width:1120,height:790},
        {width:1360,height:920},{width:99999,height:99999}
    ]
    readonly property var managedSizeIds:["compact","standard","large","fullscreen"]
    readonly property var sizeTicks:[0,33,67,100]
    readonly property int gutter:10
    readonly property int outputWidth:screen?screen.width:1440
    readonly property int outputHeight:screen?screen.height:900
    readonly property bool fullscreen:sizeTick===100
    readonly property int rightOffset:fullscreen?0:Math.max(0,Math.min(reservedRight,Math.max(0,outputWidth-340)))
    readonly property int bottomOffset:fullscreen?0:Math.min(80,Math.max(0,outputHeight-1))
    readonly property int topReserve:Math.min(85,Math.max(0,outputHeight-bottomOffset-1))
    readonly property int normalWidthBudget:Math.max(1,outputWidth-rightOffset-12-2*gutter)
    readonly property int normalHeightBudget:Math.max(1,outputHeight-bottomOffset-topReserve-2*gutter)
    // Through 99%, use the normal dock clearance exactly as Git's family
    // does. FULL alone releases placement reserves.
    readonly property var sizeStops:{
        const normalBottom=Math.min(80,Math.max(0,outputHeight-1));
        const normalTop=Math.min(85,Math.max(0,outputHeight-normalBottom-1));
        const normalRight=Math.max(0,Math.min(reservedRight,Math.max(0,outputWidth-340)));
        const width=Math.max(1,outputWidth-normalRight-12-2*gutter);
        const height=Math.max(1,outputHeight-normalBottom-normalTop-2*gutter);
        return resizeSteps.map((size,i)=>({tick:sizeTicks[i],label:i===3?"FULL":managedSizeIds[i].toUpperCase(),width:Math.min(size.width,width),height:Math.min(size.height,height)}));
    }
    readonly property var normalSize:ResizeCurve.sample(sizeTick,sizeStops)??sizeStops[1]
    readonly property int panelWidth:fullscreen?Math.max(1,outputWidth-2*gutter):normalSize.width
    readonly property int panelHeight:fullscreen?Math.max(1,outputHeight-2*gutter):normalSize.height
    function requestSizeTick(tick){
        if(!menuOpen||!ResizeCurve.validTick(tick)||tick===sizeTick
                ||(panel.managedManagementOpen&&!panel.managedManagementOwnerActive))return false;
        sizeTick=tick;return true;
    }
    function requestWindowSize(level){const i=managedSizeIds.indexOf(level);return i>=0&&requestSizeTick(sizeTicks[i]);}
    function toggle(){if(menuOpen)requestClose();else menuOpen=true;}
    function requestClose(){layoutPreferences.flush();menuOpen=false;settingsOpen=false;artboardOpen=false;helpOpen=false;}
    implicitWidth:Math.min(outputWidth,panelWidth+2*gutter)
    implicitHeight:Math.min(outputHeight,panelHeight+2*gutter)
    anchors{bottom:true;right:true}
    margins{bottom:root.bottomOffset;right:root.rightOffset}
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
                GohuText{id:title;objectName:"soulHeading";anchors.fill:parent;anchors.leftMargin:6;anchors.rightMargin:6;text:Identity.title;font.pixelSize:17;font.bold:true
                    verticalAlignment:Text.AlignVCenter;color:root.frameColor;elide:Text.ElideRight}
            }
        }
        managedHeaderExtras:Component{
            Row{
                spacing:3
                ActionButton{
                    id:layoutKey;objectName:"soulSettingsRecoveryButton"
                    implicitWidth:34;implicitHeight:32;width:implicitWidth;height:implicitHeight
                    label:"⚙";accentColor:Colors.yellow;selected:root.settingsOpen
                    visible:!layoutDraft.settingsToolReachable
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    Accessible.name:"Open Soul Settings (recovery)"
                    onLeftClicked:root.settingsOpen=!root.settingsOpen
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
                draft:layoutDraft;layoutPreferences:root.layoutPreferences;editorOpen:root.settingsOpen
                artboardDraft:root.artboardDraft;canvasArchive:root.canvasArchive;artboardOpen:root.artboardOpen;helpOpen:root.helpOpen
                onHelpRequested:on=>root.helpOpen=on
                onArtboardRequested:on=>root.artboardOpen=on
                onEditorRequested:on=>root.settingsOpen=on
                onCloseRequested:root.requestClose()
            }
        }
        reloadSupported:false
        currentSize:root.managedSizeIds[root.resizeLevel]
        sizeOptions:root.managedSizeIds.map(level=>({id:level,label:level.toUpperCase()}))
        tesseractResizeParent:true
        tesseractResizeProgress:root.sizeTick
        tesseractResizeStops:root.sizeStops
        onManagedResizeProgressRequested:tick=>root.requestSizeTick(tick)
        onManagedSizeRequested:level=>root.requestWindowSize(level)
        soulExplanation:Identity.title+" is the independent Post Apollo creative instrument. Its local workspace rails and tool placements are configurable. F1 opens its dedicated Help panel."
        prismExplanation:"The full static Soul artwork and flame spectrum identify "+Identity.title+". The public instrument name does not change its local document owner."
        onManagedCloseRequested:root.requestClose()
        Keys.onPressed:event=>{if(event.key===Qt.Key_F1&&event.modifiers===Qt.NoModifier){const wasSettings=root.settingsOpen;root.settingsOpen=false;root.helpOpen=wasSettings?true:!root.helpOpen;event.accepted=true;}else if(event.key===Qt.Key_Comma&&event.modifiers===Qt.ControlModifier){root.settingsOpen=!root.settingsOpen;event.accepted=true;}}
        Keys.onEscapePressed:event=>{if(!panel.dismissMenus()){if(root.settingsOpen)root.settingsOpen=false;else if(root.helpOpen)root.helpOpen=false;else if(root.artboardOpen)root.artboardOpen=false;else root.requestClose();}event.accepted=true;}
    }
}
