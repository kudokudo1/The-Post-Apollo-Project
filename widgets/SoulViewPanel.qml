import QtQuick
import "../components"

// Session display only; no artwork, export, print, or external OS authority.
Item{
    id:panel
    objectName:"soulViewPanel"
    required property var viewport
    required property var workspace
    signal closeRequested()
    property bool gridSettings:false
    property bool colorProfileSettings:false
    readonly property var shortcutRows:workspace.draft.shortcutDraft.rows
    function shortcutHint(id){
        const ids={rotate:"rotate-view",rotateLeft:"rotate-left",rotateRight:"rotate-right",flipVertical:"flip-vertical",flipHorizontal:"flip-horizontal",zoomIn:"zoom-in",zoomOut:"zoom-out",zoom:"zoom-actual",fitScreen:"zoom-fit",reset:"zoom-reset"};
        return shortcutRows.find(r=>r.id===ids[id])?.chord??"";
    }
    SoulMenuFrame{id:chrome;anchors.fill:parent;title:"VIEW";backObjectName:"soulViewBack";onBackRequested:panel.closeRequested()}
    Item{
        id:body;parent:chrome.bodyHost;anchors.fill:parent
        Flickable{
            id:scroll;objectName:"soulViewScroll";anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;clip:true
            contentWidth:width;contentHeight:column.implicitHeight;boundsBehavior:Flickable.StopAtBounds
            Column{
                id:column;width:scroll.width;spacing:3
                Repeater{
                    model:[
                        {id:"rotate",label:"Rotate"},{id:"rotateLeft",label:"Rotate Left"},{id:"rotateRight",label:"Rotate Right"},{id:"flipVertical",label:"Flip View Up / Down"},{id:"flipHorizontal",label:"Flip View Left / Right"},{id:"zoomIn",label:"Zoom In"},{id:"zoomOut",label:"Zoom Out"},{id:"zoom",label:"Zoom %"},
                        {id:"line1"},{id:"fitScreen",label:"Fit to Screen"},{id:"reset",label:"Reset Display"},{id:"fitNavigator",label:"Fit to Navigator"},{id:"print",label:"Print Size",unavailable:true},
                        {id:"line2"},{id:"scroll",label:"Scroll Bar"},{id:"selection",label:"Selection Border"},{id:"selectionLauncher",label:"Selection Launcher",unavailable:true},{id:"selectionSettings",label:"Selection Launcher Settings",unavailable:true},{id:"transform",label:"Transform Launcher",unavailable:true},{id:"text",label:"Text Launcher",unavailable:true},{id:"object",label:"Object Launcher",unavailable:true},
                        {id:"line3"},{id:"grid",label:"Grid"},{id:"ruler",label:"Ruler",unavailable:true},{id:"gridSettings",label:"Grid / Ruler Settings"},{id:"border",label:"Crop Mark / Default Border"},{id:"borderSettings",label:"Crop Mark / Default Border Settings",unavailable:true},{id:"margin",label:"Safety Margin",unavailable:true},{id:"safety",label:"Safety Information",unavailable:true}
                    ]
                    delegate:Item{
                        required property var modelData
                        width:column.width;height:modelData.id.startsWith("line")?7:25
                        Rectangle{anchors.verticalCenter:parent.verticalCenter;width:parent.width;height:1;color:Colors.orange;opacity:.65;visible:parent.modelData.id.startsWith("line")}
                        SoulMenuCommandRow{
                            id:row;anchors.fill:parent;visible:!parent.modelData.id.startsWith("line")
                            objectName:"soulView_"+parent.modelData.id
                            textOnly:true;labelFontSize:10
                            readonly property bool checkable:["scroll","selection","selectionLauncher","transform","text","object","grid","ruler","border","margin","safety"].includes(parent.modelData.id)
                            hotkeyHint:panel.shortcutHint(parent.modelData.id)
                            checkboxIndicator:checkable
                            settingsArtwork:parent.modelData.id==="gridSettings"
                            resetArtwork:parent.modelData.id==="reset"
                            labelText:(parent.modelData.label===undefined?"":parent.modelData.id==="zoom"?("Zoom: "+Math.round(panel.viewport.zoom*100)+"%"):parent.modelData.label+(parent.modelData.unavailable?" // UNAVAILABLE":""))
                            enabled:!parent.modelData.unavailable
                            selected:parent.modelData.id==="scroll"?panel.workspace.canvasScrollbars:parent.modelData.id==="selection"?panel.viewport.selectionBorderVisible:parent.modelData.id==="grid"?panel.viewport.displayGrid:parent.modelData.id==="border"?panel.viewport.canvasBorderVisible:parent.modelData.id==="gridSettings"?panel.gridSettings:false
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            function activate(){
                                const key=parent.modelData.id;
                                if(key==="scroll")panel.workspace.draft.toggleCanvasScrollbars();
                                else if(key==="selection")panel.viewport.selectionBorderVisible=!panel.viewport.selectionBorderVisible;
                                else if(key==="grid")panel.viewport.displayGrid=!panel.viewport.displayGrid;
                                else if(key==="border")panel.viewport.canvasBorderVisible=!panel.viewport.canvasBorderVisible;
                                else if(key==="gridSettings")panel.gridSettings=!panel.gridSettings;
                                else panel.viewport.cameraCommand(key);
                            }
                            onActiveFocusChanged:if(activeFocus){const y=parent.y;scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,y<scroll.contentY?y:y+height>scroll.contentY+scroll.height?y+height-scroll.height:scroll.contentY));}
                            onTriggered:activate()
                            Keys.onReturnPressed:activate()
                            Keys.onSpacePressed:activate()
                        }
                    }
                }
                Rectangle{width:parent.width;height:1;color:Colors.orange;opacity:.65}
                SoulMenuCommandRow{
                    objectName:"soulView_colorProfilePreview"
                    width:parent.width;height:25;textOnly:true;labelFontSize:10
                    labelText:"Color Profile / Preview";checkboxIndicator:true
                    selected:panel.viewport.colorProof.active
                    enabled:panel.viewport.colorProof.supported&&!!panel.viewport.colorProof.result&&!panel.viewport.colorProof.busy
                    activeFocusOnTab:enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onActiveFocusChanged:if(activeFocus)scroll.contentY=Math.min(scroll.contentHeight-scroll.height,Math.max(0,y+height-scroll.height))
                    onTriggered:panel.viewport.colorProof.toggle()
                    Keys.onReturnPressed:panel.viewport.colorProof.toggle()
                    Keys.onSpacePressed:panel.viewport.colorProof.toggle()
                }
                SoulMenuCommandRow{
                    objectName:"soulView_colorProfileSettings"
                    width:parent.width;height:25;textOnly:true;labelFontSize:10
                    labelText:"Color Profile / Preview Settings";settingsArtwork:true;selected:panel.colorProfileSettings
                    activeFocusOnTab:true;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onActiveFocusChanged:if(activeFocus)scroll.contentY=Math.min(scroll.contentHeight-scroll.height,Math.max(0,y+height-scroll.height))
                    onTriggered:panel.colorProfileSettings=!panel.colorProfileSettings
                    Keys.onReturnPressed:panel.colorProfileSettings=!panel.colorProfileSettings
                    Keys.onSpacePressed:panel.colorProfileSettings=!panel.colorProfileSettings
                }
                Column{
                    width:parent.width;spacing:3;visible:panel.colorProfileSettings
                    SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;text:"SOURCE: "+(panel.viewport.workingProfile?.profile?.name??"sRGB display samples");color:Colors.cyan;font.pixelSize:10}
                    SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;text:!panel.viewport.colorProof.supported?"UNAVAILABLE // requires GPU RGB canvas":(panel.viewport.colorProof.result?.name??"NO OUTPUT ICC SELECTED");color:Colors.white;font.pixelSize:10}
                    SoulSettingsModeButton{
                        objectName:"soulView_chooseProofIcc";width:parent.width;height:26
                        textOnly:true;labelText:"CHOOSE OUTPUT ICC (RGB / CMYK)"
                        enabled:panel.viewport.colorProof.supported&&!panel.viewport.colorProof.busy
                        onTriggered:panel.viewport.colorProof.choose()
                    }
                    SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;text:"Canvas, Navigator and ink palettes share the display proof. Hex/RGB values stay in working space.";color:Colors.white;font.pixelSize:9}
                    SoulMenuHashText{width:parent.width;text:"RENDERING INTENT";color:Colors.cyan;font.pixelSize:10}
                    Repeater{
                        model:[{id:"perceptual",label:"Perceptual"},{id:"saturation",label:"Saturation"},{id:"relative",label:"Relative Colorimetric"},{id:"absolute",label:"Absolute Colorimetric"}]
                        SoulSettingsModeButton{
                            required property var modelData
                            objectName:"soulView_proofIntent_"+modelData.id
                            width:parent.width;height:25;textOnly:true;labelText:modelData.label
                            selected:panel.viewport.colorProof.intent===modelData.id
                            enabled:panel.viewport.colorProof.supported&&!panel.viewport.colorProof.busy
                            onTriggered:panel.viewport.colorProof.changeIntent(modelData.id)
                        }
                    }
                    SoulProofToneFields{width:parent.width;session:panel.viewport.colorProof}
                    SoulMenuHashText{width:parent.width;text:"PREVIEW SCOPE";color:Colors.cyan;font.pixelSize:10}
                    SoulSettingsModeButton{
                        objectName:"soulView_proofWindowOnly";width:parent.width;height:26;textOnly:true;labelText:"WINDOW ONLY"
                        selected:!panel.viewport.colorProof.savedMatch||panel.viewport.colorProof.windowOverride
                        enabled:!!panel.viewport.colorProof.result&&!panel.viewport.colorProof.busy
                        onTriggered:panel.viewport.colorProof.useWindowOnly()
                    }
                    SoulSettingsModeButton{
                        objectName:"soulView_proofSaveCanvas";width:parent.width;height:26;textOnly:true;labelText:"SAVE ON CANVAS"
                        selected:panel.viewport.colorProof.savedMatch&&!panel.viewport.colorProof.windowOverride
                        enabled:!!panel.viewport.colorProof.result&&!panel.viewport.colorProof.busy
                        onTriggered:panel.viewport.colorProof.saveOnCanvas()
                    }
                    SoulSettingsModeButton{
                        objectName:"soulView_removeSavedProof";width:parent.width;height:visible?26:0;visible:!!panel.viewport.colorProof.saved
                        textOnly:true;labelText:"REMOVE SAVED PROOF";enabled:!panel.viewport.colorProof.busy
                        onTriggered:panel.viewport.colorProof.removeSaved()
                    }
                    SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:10;text:panel.viewport.colorProof.notice}
                }
                Column{
                    width:parent.width;spacing:3;visible:panel.gridSettings
                    SoulMenuHashText{width:parent.width;wrapMode:Text.Wrap;text:"GRID SETTINGS // RULER UNAVAILABLE. Current spacing: "+panel.viewport.gridDisplayPitch+" document px. Dense zoom uses integer major divisions.";color:Colors.white;font.pixelSize:10}
                    SoulSettingsModeButton{objectName:"soulView_gridPixel";width:parent.width;height:26;textOnly:true;labelText:"PIXEL GRID";selected:panel.viewport.pixelGrid;onTriggered:panel.viewport.pixelGrid=true}
                    SoulSettingsModeButton{objectName:"soulView_gridLogical";width:parent.width;height:26;textOnly:true;labelText:"LOGICAL GRID";selected:!panel.viewport.pixelGrid;onTriggered:panel.viewport.pixelGrid=false}
                    Repeater{
                        model:[4,8,16,32,64]
                        SoulSettingsModeButton{required property int modelData;objectName:"soulView_spacing"+modelData;width:parent.width;height:24;textOnly:true;labelText:modelData+" px";selected:panel.viewport.gridSpacing===modelData;enabled:!panel.viewport.pixelGrid;onTriggered:panel.viewport.gridSpacing=modelData}
                    }
                }
            }
        }
        NeonScrollBar{id:bar;flickable:scroll;geometryHost:body;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
    Keys.onEscapePressed:panel.closeRequested()
}
