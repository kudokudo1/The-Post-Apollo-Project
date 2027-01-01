import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services.input
import "../components"
import "SoulInstrumentIdentity.js" as Identity
import "WidgetPositionPolicy.js" as Position
import "../services/tesseract/SpatialRequestPolicy.js" as Spatial
import "../services/tesseract/ResizeCurve.js" as ResizeCurve

// A separate presentation owner. No operational tools, shared Projector
// navigation, cursor installation, audio, or storage authority is implied.
PanelWindow {
    id:root
    objectName:"soulWindow"
    property bool menuOpen:false
    onMenuOpenChanged:{if(menuOpen&&layoutDraft){layoutDraft.selectOpeningPencil();workspaceBody?.workingProfile?.activateWindow();workspaceBody?.colorProof?.activateWindow();}else if(!menuOpen){workspaceBody?.workingProfile?.deactivateWindow();workspaceBody?.colorProof?.deactivateWindow();canvasArchive.cancelPrintSelection();canvasArchive.timelapseVideo.cancelForWindowClose();shelfPicker?.cancelSoulImagePick(root)}}
    property var shelfPicker:null
    readonly property bool credenzaPickerActive:typeof shelfPicker?.ownsSoulPicker==="function"&&(shelfPicker.ownsSoulPicker(root)||shelfPicker.ownsSoulPicker(canvasArchive)||shelfPicker.ownsSoulPicker(canvasArchive.timelapseVideo)||(!!workspaceBody?.colorProof&&shelfPicker.ownsSoulPicker(workspaceBody.colorProof))||(!!workspaceBody?.workingProfile&&shelfPicker.ownsSoulPicker(workspaceBody.workingProfile)))
    function pickSaveThroughCredenza(spec,accepted,canceled){
        if(!menuOpen||!shelfPicker)return false;
        return shelfPicker.beginSoulSavePick(root,spec,accepted,canceled);
    }
    function openThroughCredenza(point){
        if(!menuOpen||canvasArchive.busy||canvasArchive.exporter.busy||!point||!shelfPicker){canvasArchive.notice="CREDENZA PICKER UNAVAILABLE";return false;}
        const origin=Qt.point(point.x,point.y);
        if(!shelfPicker.beginSoulImagePick(root,row=>{if(root.menuOpen)canvasArchive.openLocalImage(row,origin)},()=>{canvasArchive.notice="OPEN CANCELLED"})){canvasArchive.notice="CREDENZA PICKER BUSY";return false;}return true;
    }
    function importThroughCredenza(){
        const receipt=artboardDraft.fileObjectReceipt("new");
        if(!menuOpen||canvasArchive.busy||canvasArchive.exporter.busy||!receipt||!shelfPicker){canvasArchive.notice="CURRENT CANVAS NOT READY FOR IMPORT";return false;}
        if(!shelfPicker.beginSoulImagePick(root,row=>{if(root.menuOpen)canvasArchive.importLocalFileObject(row,receipt)},()=>{canvasArchive.notice="IMPORT CANCELLED"},"import")){canvasArchive.notice="CREDENZA PICKER BUSY";return false;}return true;
    }
    property var spatialRouter:null
    property var geometryStore:null
    property var requestedPosition:null
    property bool positionLocked:false
    property bool dimensionLocked:false
    property bool geometryRecovered:false
    readonly property bool geometryReady:!geometryStore||geometryRecovered
    readonly property string geometryStorageState:geometryStore?geometryStore.storageState:"unavailable"
    readonly property var savedGeometry:geometryStore&&screen?geometryStore.recordForOutput("soul",screen.name):null
    readonly property bool geometryDeferred:!!savedGeometry&&savedGeometry.positionDeferred
    readonly property bool tesseractOpen:panel.managedManagementOpen
    readonly property string savedSizeLevel:sizeTick===0?"compact":sizeTick===33?"expanded":sizeTick===67?"large":""
    readonly property bool geometryMatchesSaved:!!savedGeometry&&!geometryDeferred&&savedSizeLevel===savedGeometry.level&&positionLocked===savedGeometry.positionLocked&&dimensionLocked===savedGeometry.dimensionLocked&&samePosition(savedGeometry.position,requestedPosition)
    readonly property bool geometrySaveAvailable:geometryReady&&!!screen&&!!savedSizeLevel&&["ready","empty"].includes(geometryStorageState)&&(!requestedPosition||requestedPosition.output===screen.name)&&!geometryMatchesSaved
    readonly property string geometryStorageReadout:!geometryReady?"READING SAVED GEOMETRY":geometryStorageState==="saving"?"SAVING":!geometryStore?"STORAGE UNAVAILABLE":["error","unsupported"].includes(geometryStorageState)?"STORAGE "+geometryStorageState.toUpperCase()+" // "+geometryStore.errorCode:!savedSizeLevel?"CUSTOM/FULL SIZE SESSION ONLY":geometryDeferred?"OTHER OUTPUT SAVED // EXPLICIT REPLACEMENT REQUIRED":geometryMatchesSaved?"SAVED":"SESSION ONLY // NOT SAVED"
    function samePosition(a,b){return !a||!b?!a&&!b:a.output===b.output&&a.x===b.x&&a.y===b.y;}
    function recoverGeometry(){
        if(geometryRecovered||!geometryStore||["loading","saving"].includes(geometryStorageState)||geometryStorageState==="ready"&&!screen)return false;
        if(geometryStorageState==="ready"&&savedGeometry){sizeTick=({compact:0,expanded:33,large:67})[savedGeometry.level]??33;requestedPosition=savedGeometry.position;positionLocked=savedGeometry.positionLocked;dimensionLocked=savedGeometry.dimensionLocked;}
        geometryRecovered=true;return true;
    }
    function saveGeometry(replaceOtherOutput){
        if(!menuOpen||!tesseractOpen||!geometrySaveAvailable||typeof replaceOtherOutput!=="boolean"||replaceOtherOutput!==geometryDeferred)return false;
        return geometryStore.save("soul",{level:savedSizeLevel,position:requestedPosition,positionLocked:positionLocked,dimensionLocked:dimensionLocked,keepOpen:false,startupReopen:false});
    }
    onGeometryStoreChanged:Qt.callLater(recoverGeometry)
    onScreenChanged:Qt.callLater(recoverGeometry)
    Component.onCompleted:{Qt.callLater(recoverGeometry);if(menuOpen)layoutDraft.selectOpeningPencil();}
    Connections{target:root.geometryStore;function onStorageStateChanged(){Qt.callLater(root.recoverGeometry);}}
    function submitSpatial(operation,args){const result=spatialRouter?spatialRouter.request("soul",operation,args):Spatial.dispatch(Spatial.localBackend(null,null,null,root),"soul",operation,args);return result.accepted===true;}

    property bool settingsOpen:false
    property bool artboardOpen:false
    property bool helpOpen:false
    property Item workspaceBody:null
    readonly property alias artboardDraft:artboardDraft
    SoulArtboardDraft{id:artboardDraft;rgbaTileEnabled:true}
    readonly property alias canvasArchive:canvasArchive
    SoulCanvasArchiveReader{id:canvasArchive;doc:artboardDraft;destinationPicker:(spec,accepted,canceled)=>root.pickSaveThroughCredenza(spec,accepted,canceled)}
    readonly property alias layoutDraft:layoutDraft
    SoulLayoutDraft{id:layoutDraft}
    SoulColorSetStore{id:colorSets;draft:layoutDraft.colorSetDraft}
    readonly property alias layoutPreferences:layoutPreferences
    SoulLayoutPreferences{id:layoutPreferences;draft:layoutDraft}
    readonly property alias newCanvasPreferences:newCanvasPreferences
    SoulCanvasNewPreferences{id:newCanvasPreferences;doc:artboardDraft}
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
    readonly property var positionOutput:screen?{x:0,y:0,width:outputWidth,height:outputHeight}:null
    readonly property var positionArea:positionOutput?{x:0,y:topReserve,width:outputWidth,height:outputHeight-topReserve-bottomOffset}:null
    readonly property var positionFootprint:({width:implicitWidth,height:implicitHeight})
    readonly property var resolvedPosition:!fullscreen&&requestedPosition&&screen&&requestedPosition.output===screen.name?Position.leftBottomMargins(positionOutput,positionArea,positionFootprint,requestedPosition):null
    readonly property bool manualPositionActive:!!resolvedPosition&&resolvedPosition.ok
    readonly property int positionLeft:manualPositionActive?resolvedPosition.left:Math.max(0,outputWidth-implicitWidth-rightOffset)
    readonly property int positionBottom:manualPositionActive?resolvedPosition.bottom:bottomOffset
    readonly property int positionRight:manualPositionActive?Math.max(0,outputWidth-implicitWidth-positionLeft):rightOffset
    readonly property bool positionPresetAvailable:!fullscreen&&!!positionOutput&&Position.preset(positionArea,positionFootprint,0,0).ok
    function requestPosition(x,y){
        if(!menuOpen||!geometryReady||positionLocked||!positionPresetAvailable||!Number.isFinite(x)||!Number.isFinite(y))return false;
        const r=Position.leftBottomMargins(positionOutput,positionArea,positionFootprint,{x:Math.round(x),y:Math.round(y)});if(!r.ok)return false;
        requestedPosition={x:Math.round(r.x),y:Math.round(r.y),output:screen.name};return true;
    }
    function resetPosition(){if(!menuOpen||!geometryReady||positionLocked)return false;requestedPosition=null;return true;}
    function requestPositionPreset(h,v){if(!menuOpen||!tesseractOpen||!positionPresetAvailable||positionLocked)return false;const p=Position.preset(positionArea,positionFootprint,h,v);return p.ok&&requestPosition(p.x,p.y);}
    function setGeometryLocks(move,size){
        if(!menuOpen||!tesseractOpen||!geometryReady||typeof move!=="boolean"||typeof size!=="boolean")return false;
        if(move&&!positionLocked&&!requestPosition(positionLeft,outputHeight-positionBottom-implicitHeight))return false;
        positionLocked=move;dimensionLocked=size;return true;
    }
    function positionDragSnapshot(){return panel.titleDragSnapshot();}
    function requestSizeTick(tick){
        if(!menuOpen||!geometryReady||dimensionLocked||!ResizeCurve.validTick(tick)||tick===sizeTick
                ||(panel.managedManagementOpen&&!panel.managedManagementOwnerActive))return false;
        sizeTick=tick;return true;
    }
    function requestChassisLevel(level){return requestWindowSize(level);}
    function requestWindowSize(level){const i=managedSizeIds.indexOf(level);return i>=0&&requestSizeTick(sizeTicks[i]);}
    function toggle(){if(menuOpen)requestClose();else menuOpen=true;}
    function requestClose(){layoutPreferences.flush();menuOpen=false;settingsOpen=false;artboardOpen=false;helpOpen=false;}
    implicitWidth:Math.min(outputWidth,panelWidth+2*gutter)
    implicitHeight:Math.min(outputHeight,panelHeight+2*gutter)
    anchors{bottom:true;right:true}
    margins{bottom:root.positionBottom;right:root.positionRight}
    exclusiveZone:0
    WlrLayershell.layer:credenzaPickerActive?WlrLayer.Top:WlrLayer.Overlay
    WlrLayershell.keyboardFocus:menuOpen&&!credenzaPickerActive?WlrKeyboardFocus.OnDemand:WlrKeyboardFocus.None
    focusable:menuOpen&&!credenzaPickerActive
    color:"transparent"
    surfaceFormat.opaque:false
    visible:true
    mask:Region{
        x:panel.x;y:panel.y
        width:root.menuOpen&&!root.credenzaPickerActive?panel.width:0
        height:root.menuOpen&&!root.credenzaPickerActive?panel.height:0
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
        // Recesses cut the local rail and pane sheets only. The central
        // workspace and those wells share this ordinary outer backing.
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
        // No duplicate desktop-return control: the shared header X owns
        // closing. Mount recovery only when the real gear is unreachable,
        // so an empty header extra does not reserve a phantom gap.
        managedHeaderExtras:layoutDraft.settingsToolReachable?null:recoveryHeader
        Component{
            id:recoveryHeader
            SettingsButton{
                id:layoutKey;objectName:"soulSettingsRecoveryButton"
                implicitWidth:34;implicitHeight:32;width:implicitWidth;height:implicitHeight
                label:"";accentColor:Colors.yellow;selected:root.settingsOpen
                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                Accessible.name:"Open Soul Settings (recovery)"
                onLeftClicked:root.settingsOpen=!root.settingsOpen
            }
        }
        managedBody:Component{
            SoulWorkspace{
                id:workspace
                Component.onCompleted:root.workspaceBody=workspace
                Component.onDestruction:if(root.workspaceBody===workspace)root.workspaceBody=null
                chromeMenuOpen:panel.managedManagementOpen||panel.managedContextualMenuOpen
                draft:layoutDraft;tabletInventory:HardwareInventory;layoutPreferences:root.layoutPreferences;newCanvasPreferences:root.newCanvasPreferences;editorOpen:root.settingsOpen
                artboardDraft:root.artboardDraft;canvasArchive:root.canvasArchive;artboardOpen:root.artboardOpen;helpOpen:root.helpOpen
                onHelpRequested:on=>root.helpOpen=on
                onArtboardRequested:on=>root.artboardOpen=on
                onOpenLocalImageRequested:point=>root.openThroughCredenza(point)
                onImportLocalImageRequested:root.importThroughCredenza()
                onEditorRequested:on=>root.settingsOpen=on
                onCloseRequested:root.requestClose()
            }
        }
        reloadSupported:false
        geometryReady:root.geometryReady
        lockSupported:true;positionLocked:root.positionLocked;dimensionLocked:root.dimensionLocked
        positionSupported:!root.fullscreen
        geometryOutputName:root.screen?root.screen.name:""
        geometryOutput:root.positionOutput;geometryArea:root.positionArea;geometryFootprint:root.positionFootprint
        managedTitlePosition:({left:root.positionLeft,bottom:root.positionBottom})
        managedTitleDragObjectName:"soulPositionDrag"
        managedTitleDragSubmit:(operation,args)=>root.submitSpatial(operation,args)
        positionCustom:root.requestedPosition!==null
        positionReadout:root.fullscreen?"FULLSCREEN // RESIZE TO MOVE":(root.manualPositionActive?"CUSTOM":"DOCK DEFAULT")+" // X "+root.positionLeft+" / Y "+(root.outputHeight-root.positionBottom-root.implicitHeight)
        managedSemanticPresets:true
        persistenceSupported:!!root.geometryStore;persistenceAvailable:root.geometrySaveAvailable;persistenceDeferred:root.geometryDeferred;persistenceReadout:root.geometryStorageReadout
        onManagedPresetRequested:(output,horizontal,vertical)=>{if(panel.managedManagementOwnerActive&&root.screen&&output===root.screen.name)root.submitSpatial("preset",{output:output,horizontal:horizontal,vertical:vertical});}
        onManagedPositionResetRequested:if(panel.managedManagementOwnerActive)root.submitSpatial("reset",{})
        onManagedGeometrySaveRequested:replace=>{if(panel.managedManagementOwnerActive)root.saveGeometry(replace);}
        onManagedLocksRequested:(move,size)=>{if(panel.managedManagementOwnerActive)root.setGeometryLocks(move,size);}
        currentSize:root.managedSizeIds[root.resizeLevel]
        sizeOptions:root.managedSizeIds.map(level=>({id:level,label:level.toUpperCase()}))
        tesseractResizeParent:true
        tesseractResizeProgress:root.sizeTick
        tesseractResizeStops:root.sizeStops
        onManagedResizeProgressRequested:tick=>root.submitSpatial("size_tick",{tick:tick})
        onManagedSizeRequested:level=>root.submitSpatial("size",{level:level})
        soulExplanation:Identity.title+" is the independent Post Apollo creative instrument. Its local workspace rails and tool placements are configurable. F1 opens its dedicated Help panel."
        prismExplanation:"The full static Soul artwork and flame spectrum identify "+Identity.title+". The public instrument name does not change its local document owner."
        onManagedCloseRequested:root.requestClose()
        Keys.onPressed:event=>{if(event.key===Qt.Key_F1&&event.modifiers===Qt.NoModifier){const wasSettings=root.settingsOpen;root.settingsOpen=false;root.helpOpen=wasSettings?true:!root.helpOpen;event.accepted=true;}else if(event.key===Qt.Key_Comma&&event.modifiers===Qt.ControlModifier){root.settingsOpen=!root.settingsOpen;event.accepted=true;}else if(root.menuOpen&&!panel.managedManagementOpen&&!panel.managedContextualMenuOpen&&root.workspaceBody)root.workspaceBody.routePanelShortcut(event);}
        Keys.onEscapePressed:event=>{if(root.layoutDraft.cancelSnapCalibration()){event.accepted=true;return;}if(!panel.dismissMenus()){if(root.workspaceBody?.layerOpen)root.workspaceBody.closeLayer();else if(root.workspaceBody?.selectionOpen)root.workspaceBody.closeSelection();else if(root.settingsOpen)root.settingsOpen=false;else if(root.helpOpen)root.helpOpen=false;else if(root.artboardOpen)root.artboardOpen=false;else root.requestClose();}event.accepted=true;}
    }
}
