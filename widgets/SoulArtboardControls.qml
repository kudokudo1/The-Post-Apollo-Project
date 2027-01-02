import QtQuick
import QtQuick.Controls as Controls
import "../components"

Item{
    id:panel
    objectName:"soulArtboardControls"
    required property var doc
    required property var canvas
    required property var archive
    property var newCanvasPreferences:null
    signal openLocalImageRequested(var point)
    signal importLocalImageRequested()
    readonly property var printSource:doc.printMark(doc.selectedBoard)
    readonly property var printInk:canvas.drawingTools?.colorDraft??null
    property bool catalogVisible:false
    property bool saveAsPending:false
    property bool newDialogOpen:false
    property bool exportDialogOpen:false
    property bool importDialogOpen:false
    property string scopedExportMode:""
    property bool exportToApplication:false
    property bool timelapseVideoDialogOpen:false
    // Bind the intent to the exact current session board and any old
    // one-slot recovery receipt, without serializing a potentially huge canvas.
    property int canvasBurnEpoch:0
    property var canvasBurnCandidate:null
    readonly property bool canvasBurnAvailable:!!doc.selectedBoard&&!archive.busy
        &&!doc.pendingStroke&&!doc.pendingRaster&&!doc.pendingPrint&&!doc.pendingPrintStack
        &&!doc.pendingLasso&&!doc.pendingGradient&&!doc.pendingBlend&&!doc.transformDraft
        &&!doc.tabletStrokePreviews.length&&!doc.timelapsePending()&&!canvas.inlineText&&!canvas.mergeJob
    readonly property string canvasBurnKey:canvasBurnAvailable?JSON.stringify([doc.selectedId,canvasBurnEpoch,doc.deleted?.board?.id??""]):""
    Connections{
        target:panel.doc
        function onBoardsChanged(){panel.canvasBurnEpoch++}
        function onSelectedIdChanged(){panel.canvasBurnEpoch++}
        function onDeletedChanged(){panel.canvasBurnEpoch++}
    }
    function armCanvasBurn(key){
        canvasBurnCandidate=key===canvasBurnKey&&canvasBurnAvailable
            ?{key:key,id:doc.selectedId,epoch:canvasBurnEpoch,previousId:doc.deleted?.board?.id??""}:null;
    }
    function commitCanvasBurn(button,key,token){
        const c=canvasBurnCandidate;canvasBurnCandidate=null;
        if(!c||!canvasBurnAvailable||key!==canvasBurnKey||key!==c.key||doc.selectedId!==c.id
            ||canvasBurnEpoch!==c.epoch||(doc.deleted?.board?.id??"")!==c.previousId){
            button.finishBurn(key,token,false,"CANVAS CHANGED // REVIEW");return;
        }
        // Existing owner only removes the local board; its archive remains.
        const ok=doc.deleteSelected()&&!doc.board(c.id)&&doc.deleted?.board?.id===c.id;
        button.finishBurn(key,token,ok,ok?"":doc.notice||"CANVAS REMOVAL REFUSED");
    }
    signal closeRequested()
    function createNamed(){if(saveAsPending){if(archive.saveSelected(true,newName.text)){saveAsPending=false;newName.text="";return true;}return false;}if(panel.canvas.spawnHere(newName.text)){newName.text="";return true;}return false;}
    Component.onCompleted:archive.refresh()
    readonly property bool compactDocumentMenu:chrome.bodyHost.width<330
    property bool commandsVisible:true
    SoulMenuFrame{id:chrome;anchors.fill:parent;title:"CANVAS // "+panel.doc.openBoardIds.length;backObjectName:"soulArtboardControlsClose";onBackRequested:panel.closeRequested()}
    Row{
        id:compactSwitch;parent:chrome.bodyHost
        anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top
        height:panel.compactDocumentMenu?24:0;visible:panel.compactDocumentMenu
        SoulSettingsModeButton{objectName:"soulCanvasCommandsTab";width:parent.width/2;height:parent.height;textOnly:true;labelText:"CANVAS";selected:panel.commandsVisible;onTriggered:panel.commandsVisible=true}
        SoulSettingsModeButton{objectName:"soulCanvasSettingsTab";width:parent.width/2;height:parent.height;textOnly:true;settingsArtwork:true;horizontalContent:true;settingsArtworkSize:Math.max(1,height-4);labelText:"SETTINGS";selected:!panel.commandsVisible;onTriggered:panel.commandsVisible=false}
    }
    SoulCanvasDocumentMenu{
        id:documentMenu;parent:chrome.bodyHost
        x:0;y:compactSwitch.height+(compactSwitch.visible?3:0)
        width:panel.compactDocumentMenu?parent.width:Math.min(170,parent.width*.43)
        height:Math.max(0,parent.height-y)
        visible:!panel.compactDocumentMenu||panel.commandsVisible
        canClose:!!panel.doc.selectedBoard
        canExportPages:panel.doc.openBoardIds.length>=2
        canExportAnimation:panel.doc.timelapseFrameCount()>=2&&!panel.doc.timelapsePending()&&!panel.archive.timelapseVideo.busy
        onTimelapseRequested:panel.timelapseVideoDialogOpen=true
        busy:panel.archive.busy||panel.archive.exporter.busy
        onSaveRequested:{if(panel.archive.exporter.fileTarget()){panel.archive.exporter.saveKnown(panel.canvas);if(panel.compactDocumentMenu)panel.commandsVisible=false}else{panel.exportToApplication=false;panel.exportDialogOpen=true}}
        onExportLayerRequested:panel.scopedExportMode="layer"
        onExportPagesRequested:panel.scopedExportMode="pages"
        onExportRequested:{panel.exportToApplication=true;panel.exportDialogOpen=true}
        onSaveAsRequested:{panel.exportToApplication=false;panel.exportDialogOpen=true}
        onImportRequested:panel.importDialogOpen=true
        onImportClipboardRequested:panel.archive.importPicture("clipboard",panel.canvas.logicalAt(panel.canvas.width/2,panel.canvas.height/2))
        onImportPhotoRequested:panel.archive.importPicture("photo",panel.canvas.logicalAt(panel.canvas.width/2,panel.canvas.height/2))
        onOpenFileRequested:panel.openLocalImageRequested(panel.canvas.logicalAt(panel.canvas.width/2,panel.canvas.height/2))
        onCatalogRequested:{panel.catalogVisible=true;if(panel.compactDocumentMenu)panel.commandsVisible=false;panel.archive.refresh();}
        onCreateRequested:{panel.saveAsPending=false;panel.newDialogOpen=true;}
        onClosePageRequested:if(panel.doc.selectedId)panel.doc.closeTab(panel.doc.selectedId)
    }
    Flickable{
        id:scroll;parent:chrome.bodyHost
        objectName:"soulArtboardSettingsViewport"
        anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
        anchors.topMargin:compactSwitch.height+(compactSwitch.visible?3:0)
        anchors.leftMargin:panel.compactDocumentMenu?0:documentMenu.width+4
        anchors.rightMargin:bar.reservedExtent+2
        visible:!panel.compactDocumentMenu||!panel.commandsVisible
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:body.implicitHeight
        Column{
            id:body;width:scroll.width;spacing:3
            SoulMenuHashText{width:parent.width;height:20;text:"CANVAS SETTINGS";color:Colors.white;font.pixelSize:11;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
            Row{
                width:parent.width;height:24;spacing:2
                SoulSettingsModeButton{objectName:"soulArtboardNew";width:(parent.width-4)/3;height:parent.height;textOnly:true;labelFontSize:9;labelText:panel.saveAsPending?"SAVE EDITABLE COPY":"QUICK NEW";enabled:panel.saveAsPending?!panel.archive.busy:panel.doc.boardIds.length<panel.doc.maxBoards;onTriggered:panel.createNamed()}
                BurnButton{
                    id:canvasBurn
                    objectName:"soulArtboardDelete";width:(parent.width-4)/3;height:parent.height
                    burnTargetKey:panel.canvasBurnKey
                    available:panel.canvasBurnAvailable||burnWorking||burnTerminal
                    interactive:panel.canvasBurnAvailable&&!burnWorking
                    // The earlier RESTORE receipt is overwritten by another
                    // removal. Never bypass the deliberate warning in that case.
                    immediateBurnAllowed:!panel.doc.deleted
                    Accessible.name:"Burn selected local canvas"
                    Accessible.description:panel.doc.deleted?"Left twice: replaces the previous restore slot. Saved archive is not deleted.":"Left twice or right once; local canvas can be restored. Saved archive is not deleted."
                    Controls.ToolTip.visible:hovered
                    Controls.ToolTip.text:burnNotice||Accessible.description
                    onBurnArmed:key=>panel.armCanvasBurn(key)
                    onBurnCommitRequested:(key,token)=>panel.commitCanvasBurn(canvasBurn,key,token)
                }
                SoulSettingsModeButton{objectName:"soulArtboardRestore";width:(parent.width-4)/3;height:parent.height;textOnly:true;labelFontSize:9;labelText:"RESTORE";enabled:!!panel.doc.deleted;onTriggered:panel.doc.restoreDeleted()}
            }
            SoulMenuHashText{
                objectName:"soulCanvasBurnRestoreWarning";width:parent.width
                visible:canvasBurn.burnArmedState&&!!panel.doc.deleted
                height:visible?implicitHeight:0
                color:Colors.red;font.pixelSize:9;wrapMode:Text.Wrap
                text:"PREVIOUS RESTORE SLOT WILL BE REPLACED // CLICK BURN AGAIN"
            }
            Item{
                width:parent.width;height:24
                SoulMenuOutline{anchors.fill:parent;color:Colors.dark;border.color:newName.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{
                    id:newName;objectName:"soulArtboardNewName"
                    anchors.fill:parent;anchors.margins:2
                    color:Colors.white;font.pixelSize:10;verticalAlignment:TextInput.AlignVCenter
                    maximumLength:48;selectByMouse:true;clip:true
                    Accessible.name:"New artboard name (optional)"
                    Keys.onReturnPressed:event=>{panel.createNamed();event.accepted=true;}
                    Keys.onEnterPressed:event=>{panel.createNamed();event.accepted=true;}
                }
                SoulMenuHashText{anchors.fill:newName;surfaceSelectable:false;surfaceRole:"control";visible:!newName.text&&!newName.activeFocus;text:panel.saveAsPending?"EDITABLE COPY NAME":"NEW NAME (OPTIONAL)";color:Colors.cyan;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            }
            SoulSettingsModeButton{objectName:"soulCanvasArchiveSaveEditable";width:parent.width;height:24;textOnly:true;labelText:"SAVE EDITABLE";enabled:!!panel.doc.selectedBoard&&!panel.archive.busy;onTriggered:panel.archive.saveSelected(false)}
            SoulSettingsModeButton{objectName:"soulCanvasArchiveSaveCopy";width:parent.width;height:24;textOnly:true;labelText:"SAVE EDITABLE COPY";enabled:!!panel.doc.selectedBoard&&!panel.archive.busy;onTriggered:{panel.saveAsPending=true;newName.text=panel.doc.label(panel.doc.selectedId);newName.forceActiveFocus();newName.selectAll()}}
            SoulMenuHashText{width:parent.width;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap;text:panel.archive.exporter.notice;visible:!!text}
            SoulMenuHashText{objectName:"soulCanvasArchiveNotice";width:parent.width;text:panel.archive.notice;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            Row{
                width:parent.width;height:panel.catalogVisible?24:0;visible:panel.catalogVisible
                SoulMenuHashText{width:parent.width-42;height:parent.height;text:"LOCAL CANVAS LIBRARY";color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
                BackDaggerButton{objectName:"soulCanvasCatalogBack";width:42;height:parent.height;Accessible.name:"Back to canvas controls";onBackRequested:panel.catalogVisible=false}
            }
            Repeater{
                model:panel.catalogVisible?panel.archive.entries:[]
                SoulSettingsModeButton{
                    required property var modelData
                    objectName:"soulCanvasOpenSaved_"+modelData.ref.id
                    width:body.width;height:24;textOnly:true;labelFontSize:9
                    labelText:modelData.name+" // R"+modelData.ref.revision
                    interactive:!panel.archive.busy
                    onTriggered:panel.archive.open(modelData.ref)
                }
            }
            SoulMenuHashText{width:parent.width;text:"CLOSED // "+panel.doc.closedIds.length;color:Colors.rose;font.pixelSize:10;visible:panel.doc.closedIds.length>0}
            Repeater{
                model:panel.doc.closedIds
                SoulSettingsModeButton{
                    required property string modelData
                    objectName:"soulArtboardReopen_"+modelData
                    width:body.width;height:24;textOnly:true;labelFontSize:9
                    labelText:"REOPEN "+panel.doc.label(modelData)
                    onTriggered:panel.doc.reopenTab(modelData)
                }
            }
            SoulMenuHashText{width:parent.width;literalValues:[panel.doc.selectedId?panel.doc.label(panel.doc.selectedId):""];text:panel.doc.selectedId?panel.doc.label(panel.doc.selectedId)+" // "+panel.doc.selectedBoard.x+", "+panel.doc.selectedBoard.y:"NO SELECTION";font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
            Column{
                width:parent.width;spacing:3;visible:!!panel.printSource;height:visible?implicitHeight:0
                SoulMenuHashText{width:parent.width;modelInk:true;literalValues:[panel.printSource?.cmyk?.profileName??""];text:"ICC CMYK // "+(panel.printSource?.cmyk?.profileName??"");color:Colors.yellow;font.pixelSize:10;wrapMode:Text.Wrap}
                SoulMenuHashText{width:parent.width;modelInk:true;text:panel.printSource?.cmyk?.version===3?"256px tiled CMYK + alpha. Native Normal layers, brush/erase and TIFF.":panel.printSource?.cmyk?.version===2?"Native straight CMYK + alpha. Pen, pencil, brush, line and erase; profile-managed RGBA proof. Normal CMYK layers only.":"Opaque native CMYK. Pen, pencil, brush and line; profile-managed sRGB proof. Normal CMYK layers only.";color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap}
                SoulSettingsModeButton{objectName:"soulPrintFill";width:parent.width;height:26;textOnly:true;labelFontSize:9;labelText:"FILL PRINT WITH CURRENT CMYK";enabled:panel.doc.printEditable()&&!panel.archive.busy&&(panel.printInk?.selectedAlpha??0)>0;onTriggered:panel.archive.patchPrint(panel.printInk)}
                SoulSettingsModeButton{objectName:"soulPrintTiff";width:parent.width;height:26;textOnly:true;labelText:panel.doc.printComposite()?.cmyk?.version>=2?"EXPORT CMYK + ALPHA TIFF":"EXPORT CMYK TIFF";enabled:!panel.archive.busy;onTriggered:panel.archive.exportPrint()}
                SoulSettingsModeButton{width:parent.width;height:visible?26:0;visible:panel.doc.printComposite()?.cmyk?.version>=2;labelText:"EXPORT ON WHITE TIFF";textOnly:true;enabled:!panel.archive.busy;onTriggered:panel.archive.exportPrint(true)}
            }
            Row{
                width:parent.width;height:24;spacing:3;visible:!!panel.doc.selectedBoard&&!panel.printSource
                SoulSettingsModeButton{objectName:"soulTimelapseToggle";width:Math.max(72,parent.width*.53);height:parent.height;textOnly:true;labelFontSize:9;selected:panel.doc.timelapseState()!=="off";labelText:panel.doc.timelapseState()==="recording"?"STOP TIMELAPSE":panel.doc.timelapseState()==="paused-limit"?"RESUME TIMELAPSE":"START TIMELAPSE";onTriggered:panel.doc.setTimelapseEnabled(panel.doc.timelapseState()!=="recording")}
                SoulMenuHashText{objectName:"soulTimelapseStatus";width:Math.max(0,parent.width-parent.children[0].width-parent.spacing);height:parent.height;color:panel.doc.timelapseState()==="paused-limit"?Colors.orange:Colors.cyan;font.pixelSize:9;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;text:panel.doc.timelapseFrameCount()+" FRAMES · "+(panel.doc.timelapsePending()?"WRITING":panel.doc.timelapseState().toUpperCase())}
            }
            SoulSettingsModeButton{objectName:"soulTimelapseExport";width:parent.width;height:24;textOnly:true;labelText:"EXPORT TIMELAPSE MP4";enabled:panel.doc.timelapseFrameCount()>=2&&!panel.doc.timelapsePending()&&!panel.archive.timelapseVideo.busy;onTriggered:panel.timelapseVideoDialogOpen=true}
            SoulMenuHashText{width:parent.width;visible:!!text;color:Colors.orange;font.pixelSize:9;wrapMode:Text.Wrap;text:panel.doc.timelapseDiskOwner?.noticeFor(panel.doc.selectedId)??""}
            SoulMenuHashText{objectName:"soulTimelapseStorage";width:parent.width;visible:!!panel.doc.selectedBoard?.timelapse;color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight;text:panel.doc.selectedBoard?.timelapse?.version===2?"DISK-BACKED · LOCAL ARTWORK ONLY":Math.ceil(panel.doc.timelapseBytes()/1024)+" / "+Math.floor(panel.doc.timelapseByteLimit/1024)+" KiB · LEGACY RECORDING"}
            SoulNumberField{
                fieldId:"square";sourceKey:panel.doc.selectedId;label:panel.doc.selectedBoard?.metadata?"WIDTH":"SIZE";width:parent.width;value:panel.doc.boardWidth(panel.doc.selectedBoard)||8;minimum:8;maximum:panel.doc.maxWorld
                enabled:!!panel.doc.selectedBoard&&!panel.printSource;onValueRequested:value=>panel.doc.selectedBoard?.metadata?panel.doc.resizeSelectedDimensions(value,panel.doc.boardHeight(panel.doc.selectedBoard)):panel.doc.resizeSelected(value)
            }
            SoulNumberField{
                fieldId:"canvas-height";sourceKey:panel.doc.selectedId;label:"HEIGHT";width:parent.width;value:panel.doc.boardHeight(panel.doc.selectedBoard)||8;minimum:8;maximum:panel.doc.maxWorld
                visible:!!panel.doc.selectedBoard?.metadata;enabled:visible&&!panel.printSource;onValueRequested:value=>panel.doc.resizeSelectedDimensions(panel.doc.boardWidth(panel.doc.selectedBoard),value)
            }
            SoulNumberField{
                fieldId:"world-width";label:"WORLD W";width:parent.width;value:panel.doc.documentWidth;minimum:64;maximum:panel.doc.maxWorld
                onValueRequested:value=>panel.doc.setDocumentExtent("width",value)
            }
            SoulNumberField{
                fieldId:"world-height";label:"WORLD H";width:parent.width;value:panel.doc.documentHeight;minimum:64;maximum:panel.doc.maxWorld
                onValueRequested:value=>panel.doc.setDocumentExtent("height",value)
            }
            SoulMenuHashText{width:parent.width;text:"WORKING RGB PROFILE // "+(panel.canvas.workingProfile?.profile?.name??"sRGB (default)");color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap;visible:!!panel.doc.selectedBoard&&!panel.printSource}
            SoulSettingsModeButton{
                objectName:"soulCanvasAssignWorkingRgb";width:parent.width;height:25;textOnly:true
                labelText:"ASSIGN RGB ICC // INK VALUES UNCHANGED";enabled:panel.canvas.workingProfile?.assignable&&!panel.canvas.workingProfile.busy
                visible:!!panel.doc.selectedBoard&&!panel.printSource
                onTriggered:panel.canvas.workingProfile.chooseAssignment()
            }
            SoulSettingsModeButton{
                objectName:"soulCanvasAssignSRGB";width:parent.width;height:visible?25:0;textOnly:true
                labelText:"ASSIGN sRGB // INK VALUES UNCHANGED";visible:!!panel.canvas.workingProfile?.profile
                enabled:panel.canvas.workingProfile?.documentAssignable&&!panel.canvas.workingProfile.busy
                onTriggered:panel.canvas.workingProfile.assignSRGB()
            }
            SoulMenuHashText{width:parent.width;text:panel.canvas.workingProfile?.notice??"";color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap}
            SoulMenuHashText{width:parent.width;text:"CAMERA // "+(panel.doc.zoom*100).toFixed(panel.doc.zoom<.01?3:1)+"%";color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
            Row{
                width:parent.width;height:24;spacing:2
                SoulSettingsModeButton{objectName:"soulArtboardZoomOut";width:(parent.width-4)/3;height:parent.height;textOnly:true;labelFontSize:10;labelText:"−";onTriggered:panel.canvas.zoomCenter(panel.doc.zoom/1.25)}
                SoulSettingsModeButton{objectName:"soulArtboardZoomIn";width:(parent.width-4)/3;height:parent.height;textOnly:true;labelFontSize:10;labelText:"+";onTriggered:panel.canvas.zoomCenter(panel.doc.zoom*1.25)}
                SoulSettingsModeButton{objectName:"soulArtboardFit";width:(parent.width-4)/3;height:parent.height;textOnly:true;labelFontSize:9;labelText:"FIT";onTriggered:panel.canvas.fitDocument()}
            }
            SoulNumberField{fieldId:"pan-x";label:"GO X";width:parent.width;value:Math.round(panel.doc.cameraX);maximum:panel.doc.maxWorld;onValueRequested:value=>panel.canvas.setPan(value,panel.doc.cameraY)}
            SoulNumberField{fieldId:"pan-y";label:"GO Y";width:parent.width;value:Math.round(panel.doc.cameraY);maximum:panel.doc.maxWorld;onValueRequested:value=>panel.canvas.setPan(panel.doc.cameraX,value)}
            SoulSettingsModeButton{objectName:"soulArtboardCenter";width:parent.width;height:24;textOnly:true;labelFontSize:9;labelText:"CENTER SELECTED";enabled:!!panel.doc.selectedBoard;onTriggered:panel.canvas.centerSelected()}
            SoulMenuHashText{width:parent.width;text:panel.doc.notice;font.pixelSize:9;color:Colors.orange;wrapMode:Text.Wrap}
            SoulMenuHashText{width:parent.width;text:"OPEN CANVASES // "+panel.doc.openBoardIds.length;color:Colors.yellow;font.pixelSize:10}
            SoulSettingsModeButton{resetArtwork:true;
                objectName:"soulArtboardResetNumber";width:parent.width;height:24;textOnly:true;labelFontSize:9
                labelText:"RESET NUMBER";Accessible.name:"Reset next default Canvas name; retain every document and identity"
                onTriggered:panel.doc.resetCanvasNumber()
            }
            SoulMenuHashText{
                objectName:"soulArtboardNextDefaultName";width:parent.width;text:"NEXT // "+panel.doc.nextCanvasLabel
                color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight
            }
            Repeater{
                model:panel.doc.openBoardIds
                SoulSettingsModeButton{
                    required property string modelData
                    objectName:"soulArtboardOpen_"+modelData
                    width:body.width;height:24;textOnly:true;labelFontSize:9
                    labelText:panel.doc.label(modelData)
                    selected:panel.doc.selectedId===modelData
                    onTriggered:panel.doc.select(modelData)
                }
            }
        }
    }
    Loader{
        anchors.fill:parent;z:100;active:panel.newDialogOpen
        sourceComponent:SoulCanvasNewDialog{doc:panel.doc;canvas:panel.canvas;archive:panel.archive;preferences:panel.newCanvasPreferences;initialName:newName.text;onCanceled:panel.newDialogOpen=false;onCreated:{panel.newDialogOpen=false;newName.text="";}}
    }
    Loader{anchors.fill:parent;z:102;active:panel.timelapseVideoDialogOpen;sourceComponent:SoulTimelapseVideoDialog{doc:panel.doc;canvas:panel.canvas;video:panel.archive.timelapseVideo;onCloseRequested:panel.timelapseVideoDialogOpen=false}}
    Loader{anchors.fill:parent;z:104;active:!!panel.scopedExportMode;sourceComponent:SoulCanvasScopedExportDialog{doc:panel.doc;exporter:panel.archive.exporter;mode:panel.scopedExportMode;onCloseRequested:panel.scopedExportMode=""}}
    Loader{anchors.fill:parent;z:103;active:panel.importDialogOpen;sourceComponent:SoulCanvasImportDialog{doc:panel.doc;archive:panel.archive;onCloseRequested:panel.importDialogOpen=false;onShelfRequested:{panel.importDialogOpen=false;panel.importLocalImageRequested()}}}
    Loader{anchors.fill:parent;z:105;active:!!panel.archive.exporter.pendingReseparation;sourceComponent:SoulCmykReseparationDialog{exporter:panel.archive.exporter;canvas:panel.canvas;onSaveAsRequested:{panel.exportToApplication=false;panel.exportDialogOpen=true}}}
    Loader{anchors.fill:parent;z:101;active:panel.exportDialogOpen;sourceComponent:SoulCanvasExportDialog{doc:panel.doc;canvas:panel.canvas;archive:panel.archive;exporter:panel.archive.exporter;applicationHandoff:panel.exportToApplication;onCloseRequested:panel.exportDialogOpen=false}}
    NeonScrollBar{id:bar;parent:chrome.bodyHost;flickable:scroll.visible?scroll:null;geometryHost:chrome.bodyHost;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
}

