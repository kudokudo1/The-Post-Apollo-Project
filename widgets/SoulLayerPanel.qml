import QtQuick
import QtQuick.Controls as Controls
import "../components"

Item{
    id:panel
    objectName:"soulLayerPanel"
    required property var viewport
    required property var workspace
    signal closeRequested()
    readonly property var doc:viewport.doc
    readonly property var board:doc.selectedBoard
    readonly property var activeLayer:doc.selectedLayer(board)
    readonly property var folder:doc.selectedFolder(board)
    readonly property bool busy:!!(doc.pendingPrintStack||doc.pendingPrint||doc.pendingStroke||doc.pendingRaster||doc.pendingLasso||doc.pendingGradient||doc.pendingBlend||doc.transformDraft||viewport.mergeJob)
    readonly property bool printLayer:!!doc.printMark(board)
    readonly property bool locked:folder?doc.folderLocked(board,folder.id):!!activeLayer&&doc.layerLocked(board,activeLayer)
    readonly property var shortcutRows:workspace.draft.shortcutDraft.rows
    property string submenu:""
    property string feedback:""
    readonly property var rows:[
        {id:"new",label:"New Layer"},{id:"raster",label:"New Raster Layer",shortcut:"raster-layer"},
        {id:"correction",label:"New Correction Layer"},{id:"fill-new",label:"New Fill Layer",children:[{id:"fill-solid",label:"Solid Color"},{id:"fill-gradient",label:"Gradient"},{id:"fill-pattern",label:"Pattern"}]},{id:"folder",label:"New Layer Folder"},
        {id:"group",label:"Create Folder and Insert Layer",shortcut:"folder-layer"},
        {id:"ungroup",label:"Ungroup Layer Folders"},{id:"duplicate",label:"Duplicate Layer / Folder",shortcut:"duplicate-layer"},{id:"delete",label:"Delete Layer"},
        {id:"line1"},{id:"mask",label:"Layer Mask"},{id:"mask-invert",label:"Invert Layer Mask",shortcut:"invert-mask"},{id:"mask-selection",label:"Mask from Selection"},{id:"ruler",label:"Ruler/Frame",children:[{id:"ruler-new",label:"New Ruler Guide"},{id:"frame-new",label:"New Frame Guide"},{id:"guide-snap",label:"Snap to Selected Guide"},{id:"guide-edit",label:"Edit Guide / Operation Tool"}]},{id:"file",label:"File Object",children:[{id:"file-new",label:"Embed Local Image"},{id:"file-clipboard",label:"Embed Clipboard Image"},{id:"file-refresh",label:"Replace Source / Local Image"},{id:"file-refresh-clipboard",label:"Replace Source / Clipboard"},{id:"file-edit",label:"Edit Placement / Operation Tool"}]},
        {id:"settings",label:"Layer Settings"},{id:"style",label:"Layer Style",children:[{id:"style-copy",label:"Copy Layer Style"},{id:"style-paste",label:"Paste Layer Style"}]},{id:"selection",label:"Selection from Layer",children:[{id:"opacity",label:"Opacity"},{id:"brightness",label:"Brightness"}]},
        {id:"rasterize",label:"Rasterize"},{id:"convert",label:"Convert Layer",children:[{id:"convert-raster",label:"Raster (color)"},{id:"convert-vector",label:"Vector (editable paths/text only)"},{id:"convert-8",label:"8-bit (ink coverage)"},{id:"convert-1",label:"1-bit (threshold coverage)"},{id:"convert-halftone",label:"Halftone (screened coverage)"}]},
        {id:"line2"},{id:"transfer",label:"Transfer to Lower Layer"},{id:"below",label:"Merge with Layer Below",shortcut:"merge-below"},
        {id:"selected",label:"Merge Selected Layers",shortcut:"merge-selected"},{id:"visible",label:"Merge Visible Layers",shortcut:"merge-visible"},
        {id:"visible-copy",label:"Merge Visible to New Layer(s)"},{id:"flatten",label:"Flatten Image"},
        {id:"line3"},{id:"order",label:"Layer Order",children:[{id:"top",label:"Move to Top"},{id:"up",label:"Move Up"},{id:"down",label:"Move Down"},{id:"bottom",label:"Move to Bottom"}]},
        {id:"change",label:"Change Selected Layer",children:[{id:"above",label:"Select Layer Above",shortcut:"select-layer-above"},{id:"lower",label:"Select Layer Below",shortcut:"select-layer-below"}]}]
    readonly property var visibleRows:{const result=[];for(const r of rows){result.push(r);if(r.id===submenu&&r.children)for(const c of r.children)result.push(Object.assign({child:true},c));}return result;}
    function orderTarget(id){
        if(!board||!activeLayer||locked||printLayer||doc.isPerspectiveLayer(activeLayer))return null;
        const all=doc.layerList(board);
        if(activeLayer.clipBaseId||all.some(l=>l.clipBaseId===activeLayer.id))return null;
        // Storage is bottom-first; top/up mean a higher compositing index.
        const siblings=all.filter(l=>(l.folderId??"")===(activeLayer.folderId??"")),i=siblings.findIndex(l=>l.id===activeLayer.id);
        const target={top:siblings.length-1,up:i+1,down:i-1,bottom:0}[id];
        return target>=0&&target<siblings.length&&target!==i?{id:siblings[target].id,after:target>i}:null;
    }
    function reason(id){
        
        if(["selection","order","change","convert","ruler","file","fill-new","style"].includes(id))return "";
        if(!board)return "NO ACTIVE CANVAS";
        if(busy)return "FINISH ACTIVE ARTWORK EDIT";
        if(id.startsWith("fill-"))return doc.canCreateArtworkLayer()&&!printLayer?"":"FILL LAYER UNAVAILABLE";
        if(["new","raster","correction"].includes(id))return doc.canCreateArtworkLayer()&&(!printLayer||id==="new"||id==="raster")?"":"LAYER CREATION UNAVAILABLE";
        if(["folder","group"].includes(id))return doc.canCreateArtworkFolder()?"":"FOLDER CREATION UNAVAILABLE";
        if(id==="ungroup"){const p=doc.ungroupFoldersPlan();return p.ok?"":p.reason;}
        if(id==="duplicate"){const p=doc.duplicateRowPlan(board);return p.ok?"":p.reason;}
        if(id==="delete"){if(folder){const p=doc.folderDeletePlan(folder.id);return p.ok?"":p.reason;}return activeLayer&&!locked&&!doc.isAnimationCel(board,activeLayer.id)&&doc.perspectiveDeleteAvailable(board,activeLayer)&&(!printLayer||doc.layerList(board).length>1)?"":"LAYER LOCKED OR UNAVAILABLE";}
        if(["file-new","file-clipboard","file-refresh","file-refresh-clipboard"].includes(id))return viewport.printArchive&&!viewport.printArchive.busy&&doc.fileObjectReceipt(id.startsWith("file-refresh")?"replace":"new")?"":"FILE OBJECT SOURCE UNAVAILABLE";
        if(id==="file-edit")return doc.isFileObject(activeLayer)&&!locked?"":"SELECT AN UNLOCKED FILE OBJECT";
        if(id==="ruler-new"||id==="frame-new")return !printLayer&&doc.canCreateArtworkLayer()?"":"GUIDE CREATION UNAVAILABLE";
        if(id==="guide-snap"||id==="guide-edit")return doc.isRulerFrame(activeLayer)&&(id==="guide-snap"||!locked)?"":"SELECT AN ELIGIBLE RULER OR FRAME GUIDE";
        if(id==="mask-invert")return doc.canInvertLayerMask(activeLayer?.id)?"":"SELECT AN EDITABLE EXISTING MASK";
        if(id==="mask-selection")return doc.canMaskFromSelection()?"":"SELECT ARTWORK ON A LAYER WITHOUT A MASK";
        if(id==="mask")return activeLayer&&!locked&&!printLayer&&!doc.isGuideLayer(activeLayer)?"":"SELECT AN EDITABLE MASK-CAPABLE LAYER";
        if(id==="flatten"){const p=doc.mergePlan("flatten-alpha");return p.ok?"":p.reason;}
        if(id==="style-copy")return doc.canCopyLayerStyle(board,activeLayer)?"":"SELECT A LAYER WITH A STYLE";
        if(id==="style-paste")return doc.canPasteLayerStyle(board,activeLayer)?"":"COPY STYLE AND SELECT AN UNLOCKED STYLE-CAPABLE LAYER";
        if(id==="settings")return activeLayer||folder?"":"SELECT A LAYER OR FOLDER";
        if(id==="opacity"||id==="brightness")return viewport.selectionMenuReason(id);
        if(["transfer","below","selected","visible","visible-copy","rasterize","convert-raster","convert-vector","convert-8","convert-1","convert-halftone"].includes(id)){const p=doc.mergePlan(id);return p.ok?"":p.reason;}
        if(["top","up","down","bottom"].includes(id))return orderTarget(id)?"":"NO ELIGIBLE SIBLING IN THIS DIRECTION";
        if(id==="above"||id==="lower")return doc.layerRows(board).length?"":"NO LAYER ROWS";
        return "UNAVAILABLE";
    }
    function invokeCommand(id){
        const why=reason(id);if(why){feedback=why;return false;}
        if(["selection","order","change","convert","ruler","file","fill-new","style"].includes(id)){submenu=submenu===id?"":id;return true;}
        feedback="";let ok=false;
        if(id==="new")ok=doc.addLayer();
        else if(id==="raster")ok=doc.addRasterLayer();
        else if(id.startsWith("fill-")){const ink=workspace.draft.colorDraft,a={hex:ink.selectedHex??ink.slotHex(ink.frontSlot),alpha:ink.selectedAlpha},b={hex:ink.slotHex(ink.frontSlot==="primary"?"secondary":"primary"),alpha:255};ok=doc.addFillLayer(id.slice(5),a,b);if(ok)propertiesDialog.edit(doc.selectedBoard,doc.selectedLayer(doc.selectedBoard));}
        else if(id==="correction"){ok=doc.addAdjustmentLayer();if(ok)adjustmentDialog.edit(doc.selectedBoard,doc.selectedLayer(doc.selectedBoard));}
        else if(id==="folder")ok=doc.createFolder();
        else if(id==="group")ok=doc.createFolderForSelectedLayer();
        else if(id==="ungroup")ok=doc.ungroupSelectedFolders();
        else if(id==="duplicate")ok=doc.duplicateRow();
        else if(id==="delete")ok=deleteDialog.requestSelected();
        else if(id==="flatten")ok=flattenDialog.review();
        else if(id==="ruler-new"||id==="frame-new"){ok=doc.addRulerFrame(id==="ruler-new"?"ruler":"frame");if(ok){if(!workspace.draft.paneButtonOpen(3,0))workspace.draft.togglePaneButton(3,0);closeRequested();}}
        else if(["file-new","file-clipboard","file-refresh","file-refresh-clipboard"].includes(id))ok=viewport.printArchive.importFileObject(id.startsWith("file-refresh")?"replace":"new",id.endsWith("clipboard")?"clipboard":"photo");
        else if(id==="file-edit"){if(!workspace.draft.paneButtonOpen(3,0))workspace.draft.togglePaneButton(3,0);ok=true;closeRequested();}
        else if(id==="guide-snap")ok=doc.toggleRulerFrameSnap();
        else if(id==="guide-edit"){if(!workspace.draft.paneButtonOpen(3,0))workspace.draft.togglePaneButton(3,0);ok=true;closeRequested();}
        else if(id==="mask-invert")ok=doc.invertLayerMask(activeLayer.id);
        else if(id==="mask-selection")ok=doc.maskFromSelection();
        else if(id==="mask"){ok=doc.toggleLayerMask();if(ok)closeRequested();}
        else if(id==="style-copy")ok=doc.copyLayerStyle(activeLayer.id);
        else if(id==="style-paste")ok=doc.pasteLayerStyle(activeLayer.id);
        else if(id==="settings"){
            if(folder)ok=propertiesDialog.editFolder(board,folder);
            else if(doc.isPerspectiveLayer(activeLayer)){ok=viewport.beginPerspectiveEdit(activeLayer.id);if(ok)closeRequested();}
            else ok=propertiesDialog.edit(board,activeLayer);
        }
        else if(id==="opacity"||id==="brightness"){ok=viewport.selectionMenuAction(id);if(ok)closeRequested();}
        else if(["transfer","below","selected","visible","visible-copy","rasterize","convert-raster","convert-vector","convert-8","convert-1","convert-halftone"].includes(id))ok=viewport.mergeLayers(id);
        else if(["top","up","down","bottom"].includes(id)){const t=orderTarget(id);ok=!!t&&doc.moveLayerAt(activeLayer.id,activeLayer.folderId??"",t.id,t.after);}
        else if(id==="above"||id==="lower")ok=workspace.selectLayerRow(id==="above"?-1:1);
        if(!ok)feedback=doc.notice||"ACTION REFUSED";
        return ok;
    }
    Controls.Popup{
        id:flattenDialog;objectName:"soulFlattenReview";x:5;y:30
        width:Math.min(300,Math.max(180,panel.width-10));height:176;focus:true
        popupType:Controls.Popup.Item
        property var alphaReceipt:null
        property var paperReceipt:null
        property int sourceCount:0
        property int hiddenCount:0
        property int folderCount:0
        function review(){
            alphaReceipt=doc.mergeReceipt("flatten-alpha");paperReceipt=doc.mergeReceipt("flatten-paper");
            if(!alphaReceipt||!paperReceipt)return false;
            sourceCount=doc.layerList(board).length;hiddenCount=sourceCount-alphaReceipt.ids.length;folderCount=doc.folders(board).length;
            open();return true;
        }
        function commit(receipt){
            if(!receipt)return false;
            if(!viewport.mergeLayers(receipt.mode,receipt)){panel.feedback=doc.notice;return false;}
            close();return true;
        }
        onClosed:{alphaReceipt=null;paperReceipt=null;}
        background:Rectangle{color:Colors.black;border.width:1;border.color:Colors.rose;PrismBorderGlow{anchors.fill:parent;compact:true;flameMode:true;strength:.65}}
        Column{anchors.fill:parent;spacing:4
            SoulMenuHashText{width:parent.width;text:"FLATTEN IMAGE";color:Colors.yellow;font.pixelSize:10}
            SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;text:"Replace "+flattenDialog.sourceCount+" source layers ("+flattenDialog.hiddenCount+" not in the visible composite) and "+flattenDialog.folderCount+" folders with one raster. All original layers removed; Undo available this session. Never bakes the editor guide.";color:Colors.white;font.pixelSize:9}
            SoulMenuCommandRow{objectName:"soulFlattenAlpha";width:parent.width;height:25;labelText:"Flatten / Keep Alpha";onTriggered:flattenDialog.commit(flattenDialog.alphaReceipt)}
            SoulMenuCommandRow{objectName:"soulFlattenPaper";width:parent.width;height:25;labelText:"Flatten / Opaque "+(flattenDialog.paperReceipt?.paper??"");onTriggered:flattenDialog.commit(flattenDialog.paperReceipt)}
            SoulCancelButton{objectName:"soulFlattenCancel";width:parent.width;height:22;label:"CANCEL";onTriggered:flattenDialog.close()}
        }
    }
    SoulLayerDeleteDialog{id:deleteDialog;objectName:"soulLayerMenuDeletePopup";owner:panel.doc;x:5;y:30}
    SoulLayerStyleDialog{id:styleDialog;owner:panel.doc;x:5;y:30}
    SoulAdjustmentDialog{id:adjustmentDialog;owner:panel.doc;x:5;y:30}
    SoulLayerPropertiesDialog{
        id:propertiesDialog;owner:panel.doc;x:5;y:30
        onStyleRequested:(boardId,layerId)=>{const b=panel.board,l=panel.doc.layerList(b).find(v=>v.id===layerId);if(b?.id===boardId&&l)styleDialog.edit(b,l);}
        onMaskRequested:(boardId,layerId)=>{if(panel.board?.id===boardId&&!panel.doc.maskEditing&&panel.doc.selectLayer(layerId)&&panel.doc.toggleLayerMask())panel.closeRequested();}
    }
    SoulMenuFrame{id:chrome;anchors.fill:parent;title:"LAYER";backObjectName:"soulLayerBack";onBackRequested:panel.closeRequested()}
    Item{
        parent:chrome.bodyHost;anchors.fill:parent
        Flickable{
            id:scroll;objectName:"soulLayerScroll";anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;clip:true
            contentWidth:width;contentHeight:column.implicitHeight;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            Column{
                id:column;width:scroll.width;spacing:3
                Repeater{
                    model:panel.visibleRows
                    Item{
                        required property var modelData;width:column.width;height:modelData.id.startsWith("line")?7:25
                        Rectangle{anchors.verticalCenter:parent.verticalCenter;width:parent.width;height:1;color:Colors.orange;opacity:.65;visible:parent.modelData.id.startsWith("line")}
                        SoulMenuCommandRow{
                            id:row;anchors.fill:parent;anchors.leftMargin:parent.modelData.child?10:0
                            visible:!parent.modelData.id.startsWith("line");objectName:"soulLayer_"+parent.modelData.id;textOnly:true;labelFontSize:10
                            readonly property string reason:visible?panel.reason(parent.modelData.id):""
                            hotkeyHint:parent.modelData.children?(panel.submenu===parent.modelData.id?"▾":"▸"):(panel.shortcutRows.find(r=>r.id===parent.modelData.shortcut)?.chord??"")
                            labelText:parent.modelData.label??""
                            enabled:!reason;opacity:enabled?1:.45
                            checkboxIndicator:parent.modelData.id==="guide-snap"
                            settingsArtwork:parent.modelData.id==="settings"
                            selected:parent.modelData.id===panel.submenu||parent.modelData.id==="mask"&&panel.doc.maskEditing||parent.modelData.id==="guide-snap"&&panel.activeLayer?.rulerFrame?.snap===true
                            Accessible.description:reason
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            function activate(){panel.invokeCommand(parent.modelData.id)}
                            onActiveFocusChanged:if(activeFocus){const y=parent.y;scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,y<scroll.contentY?y:y+height>scroll.contentY+scroll.height?y+height-scroll.height:scroll.contentY));}
                            onTriggered:activate()
                            Keys.onReturnPressed:activate()
                            Keys.onSpacePressed:activate()
                        }
                        HoverHandler{id:hint;enabled:row.visible&&!row.enabled}
                        Controls.ToolTip.visible:hint.hovered
                        Controls.ToolTip.text:row.reason
                    }
                }
                SoulMenuHashText{visible:panel.submenu==="file"&&panel.doc.isFileObject(panel.activeLayer);width:parent.width;wrapMode:Text.Wrap;text:visible?"MANAGED SOURCE R"+panel.activeLayer.content[0].object.revision+" / SHA256 "+panel.activeLayer.content[0].sha256+" / "+panel.activeLayer.content[0].width+"×"+panel.activeLayer.content[0].height+" px. Replacement is explicit; no external path retained.":"";color:Colors.cyan;font.pixelSize:9}
                SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;text:panel.feedback||(panel.submenu==="file"?panel.viewport.printArchive?.notice:"")||panel.doc.notice||"DIMMED COMMANDS // UNAVAILABLE FOR THIS LAYER OR NOT YET IMPLEMENTED";color:Colors.yellow;font.pixelSize:10}
            }
        }
        NeonScrollBar{id:bar;flickable:scroll;mountingParent:parent;geometryHost:parent;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
}
