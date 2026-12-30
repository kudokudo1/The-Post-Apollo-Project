import QtQuick
import "../components"
import "../components/TimePunctuation.js" as Typography

// Session display only; no artwork, export, print, or external OS authority.
Item{
    id:panel
    objectName:"soulViewPanel"
    required property var viewport
    required property var workspace
    signal closeRequested()
    property bool gridSettings:false
    readonly property var shortcutRows:workspace.draft.shortcutDraft.rows
    function shortcutHint(id){
        const ids={rotate:"rotate-view",zoomIn:"zoom-in",zoomOut:"zoom-out",zoom:"zoom-actual",fitScreen:"zoom-fit",reset:"zoom-reset"};
        return shortcutRows.find(r=>r.id===ids[id])?.chord??"";
    }
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:1}
    Row{
        id:header;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:5;height:28;spacing:3
        GohuText{width:Math.max(0,parent.width-48);height:parent.height;text:"VIEW";color:Colors.white;verticalAlignment:Text.AlignVCenter}
        ModeButton{width:45;height:parent.height;textOnly:true;labelText:"BACK";onTriggered:panel.closeRequested()}
    }
    Item{
        id:body;anchors.top:header.bottom;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:5
        Flickable{
            id:scroll;anchors.fill:parent;anchors.rightMargin:bar.reservedExtent;clip:true
            contentWidth:width;contentHeight:column.implicitHeight;boundsBehavior:Flickable.StopAtBounds
            Column{
                id:column;width:scroll.width;spacing:2
                Repeater{
                    model:[
                        {id:"rotate",label:"Rotate"},{id:"zoomIn",label:"Zoom In"},{id:"zoomOut",label:"Zoom Out"},{id:"zoom",label:"Zoom %"},
                        {id:"line1"},{id:"fitScreen",label:"Fit to Screen"},{id:"reset",label:"Reset Display"},{id:"fitNavigator",label:"Fit to Navigator"},{id:"print",label:"Print Size",unavailable:true},
                        {id:"line2"},{id:"scroll",label:"Scroll Bar"},{id:"selection",label:"Selection Border"},{id:"selectionLauncher",label:"Selection Launcher",unavailable:true},{id:"selectionSettings",label:"Selection Launcher Settings",unavailable:true},{id:"transform",label:"Transform Launcher",unavailable:true},{id:"text",label:"Text Launcher",unavailable:true},{id:"object",label:"Object Launcher",unavailable:true},
                        {id:"line3"},{id:"grid",label:"Grid"},{id:"ruler",label:"Ruler",unavailable:true},{id:"gridSettings",label:"Grid / Ruler Settings"},{id:"border",label:"Crop Mark / Default Border"},{id:"borderSettings",label:"Crop Mark / Default Border Settings",unavailable:true},{id:"margin",label:"Safety Margin",unavailable:true},{id:"safety",label:"Safety Information",unavailable:true}
                    ]
                    delegate:Item{
                        required property var modelData
                        width:column.width;height:modelData.id.startsWith("line")?7:26
                        Rectangle{anchors.verticalCenter:parent.verticalCenter;width:parent.width;height:1;color:Colors.orange;opacity:.65;visible:parent.modelData.id.startsWith("line")}
                        ModeButton{
                            id:row;anchors.fill:parent;visible:!parent.modelData.id.startsWith("line")
                            objectName:"soulView_"+parent.modelData.id
                            textOnly:true;labelFontSize:10;bordered:false
                            readonly property bool checkable:["scroll","selection","selectionLauncher","transform","text","object","grid","ruler","border","margin","safety"].includes(parent.modelData.id)
                            readonly property string hotkeyHint:panel.shortcutHint(parent.modelData.id)
                            labelText:(checkable?(selected?"✓  ":"□  "):"")+(parent.modelData.label===undefined?"":parent.modelData.id==="zoom"?("Zoom: "+Math.round(panel.viewport.zoom*100)+"%"):parent.modelData.label+(parent.modelData.unavailable?" // UNAVAILABLE":""))+(hotkeyHint?"   "+hotkeyHint:"")
                            // Preserve the canonical ModeButton label/glow and the
                            // underlying plain value; tint only its key-chord run.
                            labelTextFormatter:value=>{
                                const text=String(value),hint=row.hotkeyHint;
                                if(!hint||!text.endsWith(hint))return Typography.plain(text);
                                const prefix=text.slice(0,-hint.length);
                                return Typography.plain(prefix)+'<font color="'+String(row.pressed?row.pressedPrimaryColor:Colors.orange)+'">'+Typography.escapePart(hint)+'</font>';
                            }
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
                Column{
                    width:parent.width;spacing:3;visible:panel.gridSettings
                    GohuText{width:parent.width;wrapMode:Text.Wrap;text:"GRID SETTINGS // RULER UNAVAILABLE. Current spacing: "+panel.viewport.gridDisplayPitch+" document px. Dense zoom uses integer major divisions.";color:Colors.white;font.pixelSize:10}
                    ModeButton{objectName:"soulView_gridPixel";width:parent.width;height:26;textOnly:true;labelText:"PIXEL GRID";selected:panel.viewport.pixelGrid;onTriggered:panel.viewport.pixelGrid=true}
                    ModeButton{objectName:"soulView_gridLogical";width:parent.width;height:26;textOnly:true;labelText:"LOGICAL GRID";selected:!panel.viewport.pixelGrid;onTriggered:panel.viewport.pixelGrid=false}
                    Repeater{
                        model:[4,8,16,32,64]
                        ModeButton{required property int modelData;objectName:"soulView_spacing"+modelData;width:parent.width;height:24;textOnly:true;labelText:modelData+" px";selected:panel.viewport.gridSpacing===modelData;enabled:!panel.viewport.pixelGrid;onTriggered:panel.viewport.gridSpacing=modelData}
                    }
                }
            }
        }
        NeonScrollBar{id:bar;flickable:scroll;geometryHost:body;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
    Keys.onEscapePressed:panel.closeRequested()
}
