import QtQuick
import "../components"
import "SoulShortcutPolicy.js" as Shortcuts

Item {
    id:root
    objectName:"soulWorkspace"
    required property var draft
    property var layoutPreferences:null
    property var tabletInventory:null
    property var newCanvasPreferences:null
    required property bool editorOpen
    required property var artboardDraft
    required property var canvasArchive
    required property bool artboardOpen
    required property bool helpOpen
    signal helpRequested(bool on)
    signal artboardRequested(bool on)
    signal openLocalImageRequested(var point)
    signal importLocalImageRequested()
    signal editorRequested(bool on)
    signal closeRequested()
    property bool penOpen:false
    property bool chromeMenuOpen:false
    property bool viewOpen:false
    readonly property alias colorProof:canvasViewport.colorProof
    readonly property alias workingProfile:canvasViewport.workingProfile
    property bool selectionOpen:false
    property bool perspectiveOpen:false
    property bool layerOpen:false
    function closeLayer(){layerOpen=false;canvasFocusTimer.restart();return true;}
    function closePerspective(){perspectiveOpen=false;canvasFocusTimer.restart();return true;}
    function closeSelection(){selectionOpen=false;canvasFocusTimer.restart();return true;}
    readonly property bool canvasScrollbars:draft.scrollbarMode("vertical")!=="off"||draft.scrollbarMode("horizontal")!=="off"
    function closeView(){viewOpen=false;canvasFocusTimer.restart();}
    Component.onDestruction:if(draft?.penProfile)draft.penProfile.testMode=false
    function closePen(){penOpen=false;draft.penProfile.testMode=false;canvasViewport.forceActiveFocus();}
    onEditorOpenChanged:{if(editorOpen){if(penOpen)closePen();if(viewOpen)closeView();if(selectionOpen)closeSelection();if(perspectiveOpen)closePerspective();if(layerOpen)closeLayer();}else canvasFocusTimer.restart()}
    onArtboardOpenChanged:{if(artboardOpen){if(penOpen)closePen();if(viewOpen)closeView();if(selectionOpen)closeSelection();if(perspectiveOpen)closePerspective();if(layerOpen)closeLayer();}else canvasFocusTimer.restart()}
    onHelpOpenChanged:{if(helpOpen){if(penOpen)closePen();if(viewOpen)closeView();if(selectionOpen)closeSelection();if(perspectiveOpen)closePerspective();if(layerOpen)closeLayer();}else canvasFocusTimer.restart()}
    onVisibleChanged:if(visible)canvasFocusTimer.restart()
    Component.onCompleted:canvasFocusTimer.restart()
    Timer{
        id:canvasFocusTimer;interval:0
        onTriggered:if(root.visible&&canvasViewport.visible&&!root.editorOpen&&!root.artboardOpen&&!root.helpOpen&&!root.penOpen&&!root.viewOpen&&!root.selectionOpen&&!root.perspectiveOpen&&!root.layerOpen&&!root.chromeMenuOpen&&!Shortcuts.protectedEditorFocus(root.Window.window?.activeFocusItem))canvasViewport.forceActiveFocus()
    }
    property string placingKind:""
    property var placingId:null
    property var placementPreview:null
    // Local document shortcut lane: native inputs, selectors and overlays
    // keep their own event ownership. No compositor/global shortcuts.
    property string shortcutCycleKey:""
    property bool applyingShortcutTool:false
    Connections{
        target:root.draft
        function onPaneOneActiveButtonChanged(){
            if(!root.applyingShortcutTool)root.shortcutCycleKey="";
        }
    }
    Connections{target:root.draft.shortcutDraft;function onOverridesChanged(){root.shortcutCycleKey="";}}
    // Same row order as Pane 6. Folder collapse hides presentation rows;
    // eye-hidden or locked artwork remains selectable when its row is shown.
    function selectLayerRow(delta){
        const b=artboardDraft.selectedBoard;if(!b)return false;
        const rows=artboardDraft.layerRows(b);if(!rows.length)return false;
        let id=b.selectedFolderId||b.selectedLayerId,index=rows.findIndex(r=>r.id===id);
        // A selected descendant may have been hidden by folder collapse.
        // Resolve its nearest actually displayed ancestor, without expanding it.
        if(index<0){
            const layer=artboardDraft.layerList(b).find(l=>l.id===id),folders=artboardDraft.folders(b);
            let parent=layer?.folderId??folders.find(f=>f.id===id)?.parentId??"";
            for(let n=0;parent&&n<8;n++){
                index=rows.findIndex(r=>r.id===parent);if(index>=0)break;
                parent=folders.find(f=>f.id===parent)?.parentId??"";
            }
        }
        if(index<0)index=delta<0?rows.length: -1;
        const row=rows[Math.max(0,Math.min(rows.length-1,index+delta))];
        if(row.id===id)return true;
        return row.kind==="folder"?artboardDraft.selectFolder(row.id):artboardDraft.selectLayer(row.id);
    }
    // The editable Open Hotkeys action leads to the same existing Help
    // owner. It never mounts a second editor or captures text-field input.
    function routeOpenHotkeys(event,fromPanel=false){
        if(event.key===Qt.Key_Delete&&event.modifiers===Qt.NoModifier){event.accepted=true;if(!event.isAutoRepeat)canvasViewport.clearLayerPixels();return true;}
        const entry=Shortcuts.binding(event.key,event.modifiers,draft.shortcutDraft?.overrides??{});
        if(!entry||entry.kind!=="menu"||entry.action!=="openHotkeys")return false;
        const focusItem=root.Window.window?.activeFocusItem;
        if(!root.visible||!canvasViewport.visible||(!fromPanel&&!Shortcuts.within(focusItem,root))||
            Shortcuts.protectedEditorFocus(focusItem)||root.artboardOpen||root.penOpen||root.viewOpen||root.selectionOpen||
            root.perspectiveOpen||root.layerOpen||root.chromeMenuOpen||root.placingKind||draft.snapCalibration||artboardDraft.pendingStroke||
            artboardDraft.pendingLasso||artboardDraft.pendingGradient||canvasViewport.draggingBoard||canvasViewport.brushSizingActive||!!canvasViewport.cameraOrbit)
            return false;
        if(event.isAutoRepeat){event.accepted=true;return true;}
        shortcutCycleKey="";
        if(root.editorOpen){
            // Stay in the existing Settings owner when already editing settings.
            if(settings.item)settings.item.hotkeysMode=true;else return false;
        }else{
            hotkeysRequested=true;
            root.helpRequested(true);
            if(helpPanel.item){helpPanel.item.page="hotkeys";helpPanel.item.forceActiveFocus();hotkeysRequested=false;}
        }
        event.accepted=true;return true;
    }
    property bool hotkeysRequested:false
    function routeToolShortcut(event,fromPanel=false){
        if(routeOpenHotkeys(event,fromPanel))return true;
        const focusItem=root.Window.window?.activeFocusItem;
        if(!root.visible||!canvasViewport.visible||root.editorOpen||root.artboardOpen||root.helpOpen||root.penOpen||root.viewOpen||root.selectionOpen||root.perspectiveOpen||root.layerOpen||root.chromeMenuOpen||root.placingKind||
            (!fromPanel&&!Shortcuts.within(focusItem,root))||Shortcuts.protectedEditorFocus(focusItem)||
            artboardDraft.pendingStroke||canvasViewport.draggingBoard||canvasViewport.brushSizingActive||!!canvasViewport.cameraOrbit)
            return false;
        const entry=Shortcuts.binding(event.key,event.modifiers,draft.shortcutDraft?.overrides??{});
        if(!entry)return false;
        // Deselect may deliberately cancel a transient region gesture; other
        // commands retain the existing in-gesture guard.
        if((artboardDraft.pendingLasso||artboardDraft.pendingGradient)&&entry.action!=="clearRegion")return false;
        // Pending operations without a real owner are deliberately unhandled;
        // named pending tools may use their existing visible unavailable UI.
        if(entry.kind==="pending"||(entry.kind==="command"&&typeof artboardDraft[entry.action]!=="function")){shortcutCycleKey="";return false;}
        if(event.isAutoRepeat&&!Shortcuts.allowsRepeat(entry)){event.accepted=true;return true;}
        if(entry.kind==="tools"){
            const choice=Shortcuts.nextTool(entry,shortcutCycleKey,draft.paneOneActiveButton);
            const parts=choice.id.split(":").map(Number);
            if(!draft.validPaneButton(parts[0],parts[1]))return false;
            if(draft.paneOneActiveButton!==choice.id){
                applyingShortcutTool=true;
                let selected=false;
                try{selected=draft.togglePaneButton(parts[0],parts[1]);}
                finally{applyingShortcutTool=false;}
                if(!selected)return false;
            }
            shortcutCycleKey=entry.key;event.accepted=true;return true;
        }
        shortcutCycleKey="";
        if(entry.kind==="snap"){if(!canvasViewport.selectSnapMode(Number(entry.action)))return false;}
        else if(entry.action==="swapSlots"&&entry.kind==="ink")draft.colorDraft.swapSlots();
        else if(entry.action==="toggleTransparency"&&entry.kind==="ink")draft.colorDraft.toggleTransparency();
        else if(entry.kind==="layer"&&entry.action==="selectLayerAbove")selectLayerRow(-1);
        else if(entry.kind==="layer"&&entry.action==="selectLayerBelow")selectLayerRow(1);
        else if(entry.action==="smallerBrushPreset")draft.stepBrushSize(-1);
        else if(entry.action==="largerBrushPreset")draft.stepBrushSize(1);
        else if(entry.action==="previousSubtool")draft.stepSubtool(-1);
        else if(entry.action==="nextSubtool")draft.stepSubtool(1);
        else if(entry.action==="temporaryEyedropper")draft.beginTemporaryEyedropper();
        else if(Shortcuts.cameraCommandFor(entry))canvasViewport.cameraCommand(Shortcuts.cameraCommandFor(entry));
        else if(entry.action==="undoStroke")canvasViewport.undoEdit();
        else if(entry.action==="redoStroke")canvasViewport.redoEdit();
        else if(entry.action==="invertActiveMask"){if(!artboardDraft.maskEditing)return false;artboardDraft.invertActiveMask();}
        else if(entry.action==="clearRegion")canvasViewport.deselectRegion();
        else if(entry.action==="selectAllRegion")canvasViewport.selectionMenuAction("all");
        else if(entry.action==="inverseRegion")canvasViewport.selectionMenuAction("inverse");
        else if(entry.action==="drawRegionBorder")canvasViewport.selectionMenuAction("border");
        else if(entry.action==="meshTransformSelection"){if(draft.paneOneActiveButton!=="1:7")draft.togglePaneButton(1,7);else canvasViewport.meshTransformSelection();}
        else if(entry.action==="moveSelection")canvasViewport.moveSelection();
        else if(entry.action==="scaleRotateSelection")canvasViewport.scaleRotateSelection();
        else if(entry.action==="freeTransformSelection")canvasViewport.freeTransformSelection();
        else if(entry.action==="copySelection")canvasViewport.copySelection();
        else if(entry.action==="cutSelection")canvasViewport.cutSelection();
        else if(entry.action==="duplicateRow")artboardDraft.duplicateRow();
        else if(entry.action==="addRasterLayer")artboardDraft.addRasterLayer();
        else if(entry.action==="toggleLayerClip"){artboardDraft.toggleLayerClip();canvasViewport.showMergeFeedback();}
        else if(entry.action==="mergeBelow")canvasViewport.mergeLayers("below");
        else if(entry.action==="mergeSelected")canvasViewport.mergeLayers("selected");
        else if(entry.action==="mergeVisible")canvasViewport.mergeLayers("visible");
        else if(entry.action==="deleteOutsideSelection")canvasViewport.deleteOutsideSelection();
        else if(entry.action==="pasteSelection")canvasViewport.pasteSelection();
        else if(entry.action==="createFolderForSelectedLayer"&&typeof artboardDraft.createFolderForSelectedLayer==="function"){event.accepted=true;artboardDraft.createFolderForSelectedLayer();return true;}
        else return false;
        event.accepted=true;return true;
    }
    function routePerspectiveShortcut(event){
        if(!perspectiveOpen||Shortcuts.protectedEditorFocus(root.Window.window?.activeFocusItem))return false;
        const entry=Shortcuts.binding(event.key,event.modifiers,draft.shortcutDraft.overrides);
        if(!entry||entry.kind!=="snap")return false;
        if(!event.isAutoRepeat&&!canvasViewport.selectSnapMode(Number(entry.action)))return false;
        event.accepted=true;return true;
    }
    function routeViewShortcut(event){
        if(!viewOpen||Shortcuts.protectedEditorFocus(root.Window.window?.activeFocusItem))return false;
        const entry=Shortcuts.binding(event.key,event.modifiers,draft.shortcutDraft.overrides);
        const command=Shortcuts.cameraCommandFor(entry);if(!command)return false;
        if(!event.isAutoRepeat)canvasViewport.cameraCommand(command);
        event.accepted=true;return true;
    }
    function routeSelectionShortcut(event){
        if(!selectionOpen||Shortcuts.protectedEditorFocus(root.Window.window?.activeFocusItem))return false;
        const entry=Shortcuts.binding(event.key,event.modifiers,draft.shortcutDraft.overrides);
        const action=entry?({selectAllRegion:"all",clearRegion:"deselect",inverseRegion:"inverse",drawRegionBorder:"border",scaleRotateSelection:"transform",meshTransformSelection:"mesh"})[entry.action]:"";
        if(!action)return false;if(event.isAutoRepeat){event.accepted=true;return true;}
        runSelectionAction(action);event.accepted=true;return true;
    }
    function runSelectionAction(action){
        const ok=canvasViewport.selectionMenuAction(action);
        if(ok&&(action==="transform"||action==="mesh"))closeSelection();
        return ok;
    }
    function routeLayerShortcut(event){
        if(!layerOpen||!layerPanel.item||Shortcuts.protectedEditorFocus(root.Window.window?.activeFocusItem))return false;
        const entry=Shortcuts.binding(event.key,event.modifiers,draft.shortcutDraft.overrides);
        const action=entry?({duplicateRow:"duplicate",addRasterLayer:"raster",createFolderForSelectedLayer:"group",mergeBelow:"below",mergeSelected:"selected",mergeVisible:"visible",selectLayerAbove:"above",selectLayerBelow:"lower"})[entry.action]:"";
        if(!action)return false;
        if(!event.isAutoRepeat)layerPanel.item.invokeCommand(action);
        event.accepted=true;return true;
    }
    function routePanelShortcut(event){return routeLayerShortcut(event)||routeSelectionShortcut(event)||routePerspectiveShortcut(event)||routeToolShortcut(event,true);}
    Keys.priority:Keys.AfterItem
    Keys.onPressed:event=>{if(root.draft.snapCalibration&&event.key===Qt.Key_Escape){root.draft.cancelSnapCalibration();event.accepted=true;}else if(root.layerOpen&&event.key===Qt.Key_Escape){root.closeLayer();event.accepted=true;}else if(root.perspectiveOpen&&event.key===Qt.Key_Escape){root.closePerspective();event.accepted=true;}else if(root.selectionOpen&&event.key===Qt.Key_Escape){root.closeSelection();event.accepted=true;}else if(root.viewOpen&&event.key===Qt.Key_Escape){root.closeView();event.accepted=true;}else if(root.penOpen&&event.key===Qt.Key_Escape){root.closePen();event.accepted=true;}else if(root.helpOpen&&event.key===Qt.Key_Escape){root.helpRequested(false);event.accepted=true;}else if(!root.routeLayerShortcut(event)&&!root.routeSelectionShortcut(event)&&!root.routePerspectiveShortcut(event)&&!root.routeViewShortcut(event))root.routeToolShortcut(event);}

    readonly property var placementRails:[dropTop1,dropTop2,dropLeftOuter,dropLeftInner,dropRightInner,dropRightOuter]
    function beginPlacement(kind,id){
        if(placingKind||editorOpen||artboardOpen||helpOpen)return false;
        if(kind==="pane"&&!draft.validPane(id)||kind==="tool"&&!draft.tool(id)||!["pane","tool"].includes(kind))return false;
        placingKind=kind;placingId=id;placementPreview=null;return true;
    }
    function updatePlacement(point){
        if(!placingKind)return false;
        for(const rail of placementRails){
            if(!rail.visible||rail.width<=0||rail.height<=0)continue;
            const q=mapToItem(rail,point.x,point.y);
            if(q.x<0||q.y<0||q.x>=rail.width||q.y>=rail.height)continue;
            const plan=rail.proposed(placingKind,placingId,q);
            if(!plan){placementPreview=null;return false;}
            const xy=rail.mapToItem(root,plan.x,plan.y);
            placementPreview=Object.assign({},plan,{x:xy.x,y:xy.y});
            return true;
        }
        placementPreview=null;return false;
    }
    function cancelPlacement(){placingKind="";placingId=null;placementPreview=null;}
    function finishPlacement(point){
        updatePlacement(point);
        const plan=placementPreview;cancelPlacement();
        if(!plan)return false;
        return plan.kind==="pane"?(plan.stackTarget!==null&&plan.stackTarget!==undefined?draft.stackPane(plan.id,plan.stackTarget):draft.movePane(plan.id,plan.railId,plan.index)):draft.moveTool(plan.id,plan.railId,plan.index);
    }
    Rectangle{
        objectName:"soulPlacementPreview"
        z:1000;visible:root.placementPreview!==null
        x:root.placementPreview?.x??0;y:root.placementPreview?.y??0
        width:root.placementPreview?.width??0;height:root.placementPreview?.height??0
        color:root.placementPreview?.stackTarget?Colors.magenta:Colors.black
        opacity:root.placementPreview?.stackTarget ? .45 : .15
        border.width:root.placementPreview?.stackTarget?2:0;border.color:Colors.magenta
        GohuText{anchors.centerIn:parent;width:parent.width;visible:!!root.placementPreview?.stackTarget;text:"STACK";font.pixelSize:9;color:Colors.white;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
    }
    readonly property int gap:5
    function raw(id){return draft.visibleRail(id)?draft.extent(id):0;}
    function gapFor(size){return size>0?gap:0;}
    readonly property real topBudget:Math.max(0,height-Math.min(80,height*.40)-gapFor(raw("upper-1"))-gapFor(raw("upper-2")))
    readonly property real topFactor:Math.min(1,topBudget/Math.max(1,raw("upper-1")+raw("upper-2")))
    readonly property real upper1:Math.floor(raw("upper-1")*topFactor)
    readonly property real upper2:Math.floor(raw("upper-2")*topFactor)
    readonly property real verticalStart:upper1+gapFor(upper1)+upper2+gapFor(upper2)
    readonly property real bodyHeight:Math.max(0,height-verticalStart)
    readonly property real sideBudget:Math.max(0,width-Math.min(100,width*.40)-gapFor(raw("left-outer"))-gapFor(raw("left-inner"))-gapFor(raw("right-inner"))-gapFor(raw("right-outer")))
    readonly property real sideFactor:Math.min(1,sideBudget/Math.max(1,raw("left-outer")+raw("left-inner")+raw("right-inner")+raw("right-outer")))
    readonly property real lo:Math.floor(raw("left-outer")*sideFactor)
    readonly property real li:Math.floor(raw("left-inner")*sideFactor)
    readonly property real ri:Math.floor(raw("right-inner")*sideFactor)
    readonly property real ro:Math.floor(raw("right-outer")*sideFactor)
    readonly property real leftInset:lo+gapFor(lo)+li+gapFor(li)
    readonly property real rightInset:ro+gapFor(ro)+ri+gapFor(ri)
    function railActual(id){return ({"upper-1":upper1,"upper-2":upper2,"left-outer":lo,"left-inner":li,"right-inner":ri,"right-outer":ro})[id]??0;}
    function resizeRail(id,value){
        if(draft.boundaryLocked(draft.railBoundaryKey(id)))return false;
        const rail=draft.rail(id);if(!rail||!draft.visibleRail(id)||!Number.isFinite(value))return false;
        const others=draft.rails.filter(r=>r.id!==id&&r.horizontal===rail.horizontal&&draft.visibleRail(r.id)).reduce((sum,r)=>sum+draft.extent(r.id),0);
        const cap=Math.max(rail.min,Math.min(rail.max,Math.floor((rail.horizontal?topBudget:sideBudget)-others)));
        return draft.setExtent(id,Math.round(Math.max(rail.min,Math.min(cap,value))));
    }
    function invoke(id){
        if(id!=="layer"&&layerOpen)closeLayer();
        if(id==="layer"){if(layerOpen)closeLayer();else{if(selectionOpen)closeSelection();if(perspectiveOpen)closePerspective();if(penOpen)closePen();if(viewOpen)closeView();editorRequested(false);artboardRequested(false);helpRequested(false);layerOpen=true;}}
        else if(id==="selection"){if(selectionOpen)closeSelection();else{if(perspectiveOpen)closePerspective();if(penOpen)closePen();if(viewOpen)closeView();editorRequested(false);artboardRequested(false);helpRequested(false);selectionOpen=true;}}
        else if(id==="perspective"){if(perspectiveOpen)closePerspective();else{if(selectionOpen)closeSelection();if(penOpen)closePen();if(viewOpen)closeView();editorRequested(false);artboardRequested(false);helpRequested(false);perspectiveOpen=true;}}
        else if(id==="view"){if(selectionOpen)closeSelection();if(perspectiveOpen)closePerspective();if(viewOpen)closeView();else{if(penOpen)closePen();editorRequested(false);artboardRequested(false);helpRequested(false);viewOpen=true;}}
        else if(id==="pen"){if(selectionOpen)closeSelection();if(perspectiveOpen)closePerspective();if(viewOpen)closeView();if(penOpen)closePen();else{editorRequested(false);artboardRequested(false);helpRequested(false);penOpen=true;}}
        else if(id==="settings")editorRequested(!editorOpen);
        else if(id==="artboard"){const fromSettings=editorOpen||helpOpen;editorRequested(false);helpRequested(false);artboardRequested(fromSettings?true:!artboardOpen);}
        else if(id==="help"){editorRequested(false);helpRequested(!helpOpen);}
        else if(id==="workspace"){if(selectionOpen)closeSelection();if(perspectiveOpen)closePerspective();editorRequested(false);central.forceActiveFocus();}
    }
    readonly property var backdropCutouts:{
        const result=[];
        for(const rail of [dropTop1,dropTop2,dropLeftOuter,dropLeftInner,dropRightOuter,dropRightInner]){
            if(!rail?.visible)continue;
            for(const hole of rail.backdropCutouts??[])
                result.push({x:hole.x+rail.x,y:hole.y+rail.y,width:hole.width,height:hole.height,ellipse:hole.ellipse});
        }
        return result;
    }
    SoulLayoutRail{
        id:dropTop1
        activeToolIds:root.layerOpen?["layer"]:root.perspectiveOpen?["perspective"]:root.selectionOpen?["selection"]:root.viewOpen?["view"]:root.penOpen?["pen"]:root.editorOpen?["settings"]:root.helpOpen?["help"]:root.artboardOpen?["artboard"]:[];railId:"upper-1";draft:root.draft;placementHost:root;navigatorViewport:canvasViewport;x:0;y:0;width:root.width;height:root.upper1;visible:height>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        id:dropTop2
        activeToolIds:root.layerOpen?["layer"]:root.perspectiveOpen?["perspective"]:root.selectionOpen?["selection"]:root.viewOpen?["view"]:root.penOpen?["pen"]:root.editorOpen?["settings"]:root.helpOpen?["help"]:root.artboardOpen?["artboard"]:[];railId:"upper-2";draft:root.draft;placementHost:root;navigatorViewport:canvasViewport;x:0;y:root.upper1+root.gapFor(root.upper1);width:root.width;height:root.upper2;visible:height>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        id:dropLeftOuter
        activeToolIds:root.layerOpen?["layer"]:root.perspectiveOpen?["perspective"]:root.selectionOpen?["selection"]:root.viewOpen?["view"]:root.penOpen?["pen"]:root.editorOpen?["settings"]:root.helpOpen?["help"]:root.artboardOpen?["artboard"]:[];railId:"left-outer";draft:root.draft;placementHost:root;navigatorViewport:canvasViewport;x:0;y:root.verticalStart;width:root.lo;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        id:dropLeftInner
        activeToolIds:root.layerOpen?["layer"]:root.perspectiveOpen?["perspective"]:root.selectionOpen?["selection"]:root.viewOpen?["view"]:root.penOpen?["pen"]:root.editorOpen?["settings"]:root.helpOpen?["help"]:root.artboardOpen?["artboard"]:[];railId:"left-inner";draft:root.draft;placementHost:root;navigatorViewport:canvasViewport;x:root.lo+root.gapFor(root.lo);y:root.verticalStart;width:root.li;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        id:dropRightOuter
        activeToolIds:root.layerOpen?["layer"]:root.perspectiveOpen?["perspective"]:root.selectionOpen?["selection"]:root.viewOpen?["view"]:root.penOpen?["pen"]:root.editorOpen?["settings"]:root.helpOpen?["help"]:root.artboardOpen?["artboard"]:[];railId:"right-outer";draft:root.draft;placementHost:root;navigatorViewport:canvasViewport;x:root.width-root.ro;y:root.verticalStart;width:root.ro;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulLayoutRail{
        id:dropRightInner
        activeToolIds:root.layerOpen?["layer"]:root.perspectiveOpen?["perspective"]:root.selectionOpen?["selection"]:root.viewOpen?["view"]:root.penOpen?["pen"]:root.editorOpen?["settings"]:root.helpOpen?["help"]:root.artboardOpen?["artboard"]:[];railId:"right-inner";draft:root.draft;placementHost:root;navigatorViewport:canvasViewport;x:root.width-root.ro-root.gapFor(root.ro)-root.ri;y:root.verticalStart;width:root.ri;height:root.bodyHeight;visible:width>0
        onToolRequested:id=>root.invoke(id)
    }
    SoulRailBoundary{railId:"upper-1";workspace:root;horizontalRail:true;direction:1;x:0;y:root.upper1;width:root.width;height:root.gap;visible:root.upper1>0}
    SoulRailBoundary{railId:"upper-2";workspace:root;horizontalRail:true;direction:1;x:0;y:root.upper1+root.gapFor(root.upper1)+root.upper2;width:root.width;height:root.gap;visible:root.upper2>0}
    SoulRailBoundary{railId:"left-outer";workspace:root;horizontalRail:false;direction:1;x:root.lo;y:root.verticalStart;width:root.gap;height:root.bodyHeight;visible:root.lo>0}
    SoulRailBoundary{railId:"left-inner";workspace:root;horizontalRail:false;direction:1;x:root.lo+root.gapFor(root.lo)+root.li;y:root.verticalStart;width:root.gap;height:root.bodyHeight;visible:root.li>0}
    SoulRailBoundary{railId:"right-outer";workspace:root;horizontalRail:false;direction:-1;x:root.width-root.ro-root.gap;y:root.verticalStart;width:root.gap;height:root.bodyHeight;visible:root.ro>0}
    SoulRailBoundary{railId:"right-inner";workspace:root;horizontalRail:false;direction:-1;x:root.width-root.ro-root.gapFor(root.ro)-root.ri-root.gap;y:root.verticalStart;width:root.gap;height:root.bodyHeight;visible:root.ri>0}
    FocusScope{
        id:central
        objectName:"soulCentralWorkspace"
        x:root.leftInset;y:root.verticalStart;width:Math.max(0,root.width-root.leftInset-root.rightInset);height:root.bodyHeight
        clip:true;activeFocusOnTab:true
        SoulWorkspaceRecess{objectName:"soulCentralWorkspaceBacking";anchors.fill:parent}
        PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.48}
        readonly property bool tabsEligible:!root.draft.hideSingleTab||root.artboardDraft.openBoardIds.length>1
        readonly property int reservedTabHeight:tabsEligible?34:0
        readonly property int reservedCelHeight:root.artboardDraft.animationCelIds.length?28:0
        readonly property int artworkTop:reservedTabHeight+reservedCelHeight
        property bool tabsRevealed:false
        property bool tabsRendered:false
        function synchronizeTabs(){
            if(!tabsEligible){tabHold.stop();tabFade.stop();tabsRendered=false;tabsRevealed=false;return;}
            if(!root.draft.autoHideTabs||revealHover.hovered||tabBar.pointerWithin||tabBar.keyboardWithin){
                tabHold.stop();tabFade.stop();tabsRendered=true;tabsRevealed=true;
            }else if(tabsRendered&&!tabHold.running)tabHold.restart();
        }
        onTabsEligibleChanged:synchronizeTabs()
        Connections{target:root.draft;function onAutoHideTabsChanged(){central.synchronizeTabs();}}
        Timer{id:tabHold;interval:350;onTriggered:{if(root.draft.autoHideTabs&&!revealHover.hovered&&!tabBar.pointerWithin&&!tabBar.keyboardWithin){central.tabsRevealed=false;tabFade.restart();}}}
        Timer{id:tabFade;interval:180;onTriggered:if(!central.tabsRevealed)central.tabsRendered=false}
        Component.onCompleted:Qt.callLater(synchronizeTabs)
        SoulArtboardTabs{
            id:tabBar;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
            height:central.reservedTabHeight;doc:root.artboardDraft
            visible:central.tabsEligible&&(!root.draft.autoHideTabs||central.tabsRendered)
            enabled:visible&&(!root.draft.autoHideTabs||central.tabsRevealed)
            opacity:!root.draft.autoHideTabs||central.tabsRevealed?1:0
            Behavior on opacity{NumberAnimation{duration:180}}
            onPointerWithinChanged:central.synchronizeTabs()
            onKeyboardWithinChanged:central.synchronizeTabs()
            onTabActivated:id=>{if(root.editorOpen)root.editorRequested(false);if(root.helpOpen)root.helpRequested(false);}
        }
        Item{
            objectName:"soulTabsRevealZone"
            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
            height:Math.min(12,central.reservedTabHeight);z:90
            visible:central.tabsEligible&&root.draft.autoHideTabs
            HoverHandler{id:revealHover;target:null;onHoveredChanged:central.synchronizeTabs()}
        }
        SoulAnimationCelStrip {
            id:celStrip
            anchors.left:parent.left;anchors.right:parent.right
            y:central.reservedTabHeight;height:central.reservedCelHeight;visible:height>0
            doc:root.artboardDraft;editingBusy:!!canvasViewport.inlineText||!!canvasViewport.mergeJob
            onCelSelected:canvasFocusTimer.restart()
        }
        SoulStrokeFaderBand{
            id:strokeBand;draft:root.draft;viewport:canvasViewport
            anchors.left:parent.left;anchors.top:parent.top;anchors.bottom:parent.bottom
            anchors.topMargin:central.artworkTop+2;anchors.bottomMargin:horizontal.reservedExtent+2
            width:Math.max(0,Math.min(36,central.width*.20))
        }
        Item{
            id:contentArea
            objectName:"soulWorkspaceViewportArea"
            anchors.fill:parent;anchors.margins:2
            anchors.topMargin:central.artworkTop+2
            anchors.leftMargin:strokeBand.width+2
            anchors.rightMargin:vertical.reservedExtent+2
            anchors.bottomMargin:horizontal.reservedExtent+2
            clip:true
            function menuWidth(variant){
                const room=Math.max(0,width-8);
                if(variant==="new")return Math.min(650,room);
                if(variant==="tablet-test")return Math.min(430,room,Math.max(Math.min(240,room*.65),room*.46));
                return Math.min(430,room);
            }
            function menuHeight(variant){return Math.min(variant==="new"?640:474,Math.max(0,height-8));}
            SoulArtboardViewport{
                id:canvasViewport
                anchors.fill:parent;visible:true
                doc:root.artboardDraft;drawingTools:root.draft;printArchive:root.canvasArchive;toolShortcutHandler:root.routeToolShortcut
                penTestActive:root.penOpen&&root.draft.penProfile.testMode
                penDiagnosticsActive:root.penOpen
                middleGestureAllowed:!root.editorOpen&&!root.artboardOpen&&!root.helpOpen&&!root.penOpen&&!root.viewOpen&&!root.selectionOpen&&!root.perspectiveOpen&&!root.layerOpen&&!root.chromeMenuOpen&&!root.placingKind
            }
            SoulPenTestOverlay{id:penTest;anchors.fill:canvasViewport;z:12;visible:root.penOpen&&testing;viewport:canvasViewport;profile:root.draft.penProfile}
            Loader{
                id:layerPanel;objectName:"soulLayerPanelLoader";anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4
                width:contentArea.menuWidth("ordinary");height:contentArea.menuHeight("ordinary");active:root.layerOpen;z:14
                sourceComponent:SoulLayerPanel{viewport:canvasViewport;workspace:root;onCloseRequested:root.closeLayer()}
            }
            Loader{
                id:selectionPanel;objectName:"soulSelectionPanelLoader";anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4
                width:contentArea.menuWidth("ordinary");height:contentArea.menuHeight("ordinary");active:root.selectionOpen;z:14
                sourceComponent:SoulSelectionPanel{viewport:canvasViewport;workspace:root;onCloseRequested:root.closeSelection()}
            }
            Loader{
                id:perspectivePanel;objectName:"soulPerspectivePanelLoader";anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4
                width:contentArea.menuWidth("ordinary");height:contentArea.menuHeight("ordinary");active:root.perspectiveOpen;z:14
                sourceComponent:SoulPerspectivePanel{draft:root.draft;viewport:canvasViewport;onCloseRequested:root.closePerspective()}
            }
            Loader{
                id:penPanel;objectName:"soulPenPanelLoader";anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4
                width:contentArea.menuWidth(root.draft.penProfile.testMode?"tablet-test":"ordinary");height:contentArea.menuHeight("ordinary");active:root.penOpen;z:13
                sourceComponent:SoulPenPanel{profile:root.draft.penProfile;inventory:root.tabletInventory;onCloseRequested:root.closePen();onClearTestRequested:penTest.clear()}
            }
            Loader{
                id:viewPanel;objectName:"soulViewPanelLoader";anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4
                width:contentArea.menuWidth("ordinary");height:contentArea.menuHeight("ordinary");active:root.viewOpen;z:14
                sourceComponent:SoulViewPanel{viewport:canvasViewport;workspace:root;onCloseRequested:root.closeView()}
            }
            Loader{
                id:artboardPanel
                objectName:"soulArtboardPanel"
                anchors.left:parent.left;anchors.top:parent.top
                anchors.margins:4
                width:contentArea.menuWidth(item?.newDialogOpen?"new":"ordinary")
                height:contentArea.menuHeight(item?.newDialogOpen?"new":"ordinary")
                active:root.artboardOpen&&!root.editorOpen&&!root.helpOpen
                z:10
                sourceComponent:SoulArtboardControls{
                    doc:root.artboardDraft;canvas:canvasViewport;archive:root.canvasArchive;newCanvasPreferences:root.newCanvasPreferences
                    onOpenLocalImageRequested:point=>root.openLocalImageRequested(point)
                    onImportLocalImageRequested:root.importLocalImageRequested()
                    onCloseRequested:root.artboardRequested(false)
                }
            }
            Loader{
                id:helpPanel
                objectName:"soulHelpPanelLoader"
                anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4
                width:contentArea.menuWidth("ordinary");height:contentArea.menuHeight("ordinary")
                active:root.helpOpen&&!root.editorOpen;z:11
                onLoaded:{if(root.hotkeysRequested){item.page="hotkeys";root.hotkeysRequested=false;}item.forceActiveFocus();}
                sourceComponent:SoulHelpPanel{shortcutDraft:root.draft.shortcutDraft;onCloseRequested:root.helpRequested(false)}
            }
            Loader{
                id:settings
                objectName:"soulSettingsPanel"
                anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4
                width:contentArea.menuWidth("ordinary");height:contentArea.menuHeight("ordinary");active:root.editorOpen;z:15
                sourceComponent:SoulLayoutEditor{
                    draft:root.draft;canvasDoc:root.artboardDraft;layoutPreferences:root.layoutPreferences;externalScrollbars:false
                    onDoneRequested:{root.editorRequested(false);canvasFocusTimer.restart();}
                }
            }
        }
        readonly property var activeViewport:canvasViewport
        // The two artboard controls use the same fixed curved star silhouette
        // and real normalized scroll travel. Budget against the worst-case
        // opposite star gutter so choosing one shape cannot oscillate the other.
        readonly property int canvasStarSize:14
        readonly property int canvasStarGutter:18
        readonly property int canvasStarTravel:8
        function canvasStarFits(horizontal){
            
            const axis=horizontal?width-2-(canvasStarGutter+2):height-(artworkTop+2)-(canvasStarGutter+2);
            const cross=horizontal?height:width;
            return axis>=canvasStarSize+canvasStarTravel&&cross>=canvasStarGutter+canvasStarTravel;
        }

        NeonScrollBar{
            id:vertical
            objectName:"soulWorkspaceVerticalBar"
            visible:root.draft.scrollbarMode("vertical")!=="off";enabled:visible
            flickable:visible?central.activeViewport:null;mountingParent:central;geometryHost:central
            orientation:Qt.Vertical;placement:"right"
            handleStyle:central.canvasStarFits(false)?"star":"bar"
            starHandleSize:central.canvasStarSize;starAreaWidth:central.canvasStarGutter-2;barAreaWidth:central.canvasStarGutter-2
            customStarContour:true;handleStarPoints:4;handleStarInner:453;handleStarCurved:true
            minimumHandleHeight:Math.min(24,Math.max(4,trackLength-5))
            boxTopInset:central.artworkTop+2;boxBottomInset:horizontal.reservedExtent+2
            visibilityMode:root.draft.scrollbarMode("vertical")==="fade"?"reveal":"persistent"
            revealMode:"combined";rearmPaneHoverOnTargetChange:true;edgeInset:2
            railColor:Colors.orange;handleColor:Colors.rose;handleBorderColor:Colors.magenta
        }
        NeonScrollBar{
            id:horizontal
            objectName:"soulWorkspaceHorizontalBar"
            visible:root.draft.scrollbarMode("horizontal")!=="off";enabled:visible
            flickable:visible?central.activeViewport:null;mountingParent:central;geometryHost:central
            orientation:Qt.Horizontal;placement:"bottom"
            handleStyle:central.canvasStarFits(true)?"star":"bar"
            starHandleSize:central.canvasStarSize;starAreaWidth:central.canvasStarGutter-2;barAreaWidth:central.canvasStarGutter-2
            customStarContour:true;handleStarPoints:4;handleStarInner:453;handleStarCurved:true
            minimumHandleHeight:Math.min(24,Math.max(4,trackLength-5))
            boxLeftInset:2;boxRightEndInset:vertical.reservedExtent+2
            visibilityMode:root.draft.scrollbarMode("horizontal")==="fade"?"reveal":"persistent"
            revealMode:"combined";rearmPaneHoverOnTargetChange:true;edgeInset:2;horizontalWheelMode:"directional"
            railColor:Colors.orange;handleColor:Colors.rose;handleBorderColor:Colors.magenta
        }
    }

}
