import QtQuick
import "../components"

// The existing Loadout owner and selected target are the source. This is
// a bounded view of captured records, not a second independent editor.
Item {
    id:pane
    objectName:"creationStationLoadoutWorkspace"
    required property var session
    required property string workspaceKind
    readonly property var record:session.loadoutTargetFrame
    readonly property var document:session.currentLoadoutDocument
    property int moduleIndex:0
    property int stateIndex:0
    property string paintSection:"fill"
    readonly property var module:document?.modules?.[moduleIndex]
    readonly property var modulePaint:module?.recipe?.paint?.[stateIndex]
    readonly property string modeId:workspaceKind==="canvas"?session.selectedCanvasModeId:workspaceKind==="machine"?session.selectedMachineModeId:session.selectedMagickModeId
    readonly property var modes:workspaceKind==="canvas"?session.canvasModes:workspaceKind==="machine"?session.machineModes:session.magickModes
    readonly property bool framePaint:workspaceKind==="canvas"&&["shape","format"].includes(modeId)&&!!record
    readonly property bool frameGlow:workspaceKind==="magick"&&modeId==="effects"&&!!record
    readonly property bool moduleView:workspaceKind==="machine"
    function chooseMode(id){
        if(workspaceKind==="canvas")return session.selectCanvasMode(id)
        if(workspaceKind==="machine")return session.selectMachineMode(id)
        return session.selectMagickMode(id)
    }
    function nextTarget(){
        const list=session.loadoutTargets;
        if(!list.length)return;
        const index=list.findIndex(t=>t.widgetId===session.loadoutTarget?.widgetId&&t.frameIndex===session.loadoutTarget?.frameIndex);
        session.selectLoadoutTarget(list[(index+1)%list.length]);
    }
    function summary(){
        const d=document,r=record;
        if(!d)return "NO RESOLVED CAPTURE";
        if(workspaceKind==="canvas"){
            if(!r)return "NO CAPTURED CHASSIS";
            if(modeId==="layers"||modeId==="holes"||modeId==="forms")return "CAPTURE DID NOT INCLUDE INTERNAL GEOMETRY / FORMS.\nThe selected frame's real outer contour, fill, border and halo are preserved. No inferred layers or holes.";
            return "EXACT TARGET FRAME // "+r.variant+"\nFill "+r.fill.color+"  •  Border "+r.border.color+" / "+r.border.width+"px\nRadius "+r.surface.radius+"  •  Chamfer "+r.surface.chamferCut+"  •  Polygon "+r.surface.polygonSides+"  •  Star "+r.surface.starPoints;
        }
        if(workspaceKind==="machine"){
            if(!module?.recipe)return "MODULE "+(module?.id??"")+" // "+(module?.status??"NOT CAPTURED");
            const q=module.recipe;
            return "CAPTURED PROJECTOR-FAMILY DOCK // "+module.id+"\n"+["IDLE","HOVER","PRESS","SELECTED"][stateIndex]+"  Fill "+modulePaint.fill+"  Ink "+modulePaint.ink+"  Border "+modulePaint.border+" / "+modulePaint.width+"px\nBeam "+q.beamEnabled+" / "+q.beamRadius+"px, rear/front spectral "+q.rearStrength+" / "+q.frontStrength+"\nState recipe read-only here; other widget-specific controls were not captured.";
        }
        if(modeId==="effects"){
            const shared=d.shared.tokens;
            return "SHARED EFFECTS // EXACT READBACK\n"+Object.keys(shared).map(k=>k+" "+shared[k]).join(" · ")+
                "\nEVENT ANIMATION / SOUND / GLITTER NOT CAPTURED; SELECTED FRAME STEADY GLOW IS EDITABLE.";
        }
        if(modeId==="textures"){
            const materials=d.shared.materials;
            return "CAPTURED SHARED MATERIALS\n"+Object.keys(materials).map(k=>{const m=materials[k];return k+" "+m.base+" / "+m.edge+" / "+m.highlight+" / "+m.recess+(m.grain?" grain "+m.grain.strength+"/"+m.grain.density+"/"+m.grain.mottle:" no grain");}).join("\n")+
                "\nSELECTED FRAME HEADER MATERIAL // "+(r?.materialStatus??"NOT CAPTURED")+(r?.material?" "+r.material.base+" / "+r.material.edge+" / "+r.material.highlight+" / "+r.material.recess:"")+"\nMaterial source recipes are read-only until mapped.";
        }
        if(modeId==="icons")return "CAPTURE GAP // artwork asset bytes and icon recipes were not captured.\nKnown dock artwork inset: "+d.modules.map(m=>m.id+" "+(m.recipe?.artworkInset??"not captured")).join(" · ")+". Existing icon art is not substituted.";
        return "NO EDITABLE MANAGED HEADING FOR THIS TARGET.\nCaptured heading: "+(r?.heading?.kind??"none")+(r?.heading?.font?" / "+r.heading.font.resolvedFamily+" / "+r.heading.font.pixelSize+"px":"")+".";
    }
    Row {
        id:top;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        height:26;spacing:5
        ModeButton {
            objectName:"creationStationLoadoutWorkspaceTarget"
            width:Math.min(parent.width*.55,250);height:parent.height
            textOnly:true;labelFontSize:10
            labelText:session.loadoutTarget?.label??"SHARED // NO FRAME"
            enabled:session.loadoutTargets.length>1;onTriggered:pane.nextTarget()
        }
        GohuText {
            width:Math.max(0,parent.width-top.children[0].width-5);height:parent.height
            text:"DRAFT FROM "+session.loadoutEntry?.name+" R"+session.loadoutEntry?.ref.revision
            font.pixelSize:10;color:Colors.cyan;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter
        }
    }
    Row {
        id:rail;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
        height:28;spacing:5
        Repeater {
            model:pane.modes
            ModeButton {
                required property var modelData
                objectName:"creationStationLoadoutMode_"+modelData.id
                width:(rail.width-rail.spacing*(pane.modes.length-1))/pane.modes.length;height:rail.height
                textOnly:true;labelFontSize:10;labelText:modelData.label
                selected:pane.modeId===modelData.id;onTriggered:pane.chooseMode(modelData.id)
            }
        }
    }
    Item {
        id:body;anchors.top:top.bottom;anchors.topMargin:4;anchors.bottom:rail.top;anchors.bottomMargin:4
        anchors.left:parent.left;anchors.right:parent.right
        SectionFrame {
            id:preview;anchors.left:parent.left;anchors.top:parent.top;anchors.bottom:parent.bottom
            width:Math.floor(parent.width*.44);inset:6
            fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderWidth:1
            Loader {
                id:framePreview
                anchors.centerIn:parent;width:Math.max(1,parent.width-18);height:Math.min(120,Math.max(1,parent.height-18))
                active:!!pane.record&&!pane.moduleView
                sourceComponent:pane.record?.variant==="projector"?opticalFrame:ordinaryFrame
            }
            Component {id:ordinaryFrame;WindowPanelFrame {objectName:"creationStationLoadoutActualFramePreview"}}
            Component {id:opticalFrame;ProjectorPanelFrame {objectName:"creationStationLoadoutActualFramePreview"
                outerSpectralStrength:pane.record?.optical?.outerStrength??1.6
                innerSpectralStrength:pane.record?.optical?.innerStrength??1
                innerSpectralClip:pane.record?.optical?.innerClip??true}}
            Binding {target:framePreview.item;property:"fillColor";value:pane.record?.fill.color??Colors.black;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"fillOpacity";value:pane.record?.fill.opacity??1;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"fillVisible";value:pane.record?.fill.visible??true;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"borderColor";value:pane.record?.optical?.borderColor??pane.record?.border.color??Colors.white;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"borderWidth";value:pane.record?.optical?.borderWidth??pane.record?.border.width??1;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"borderOpacity";value:pane.record?.border.opacity??1;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"borderVisible";value:pane.record?.border.visible??true;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"radius";value:pane.record?.surface.radius??0;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"surfaceOpacity";value:pane.record?.surface.opacity??1;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"glowVisible";value:pane.record?.halo.visible??false;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"glowColor";value:pane.record?.halo.color??Colors.white;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"closeGlowSpread";value:pane.record?.halo.closeSpread??0;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"closeGlowOpacity";value:pane.record?.halo.closeOpacity??0;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"wideGlowSpread";value:pane.record?.halo.wideSpread??0;when:!!framePreview.item}
            Binding {target:framePreview.item;property:"wideGlowOpacity";value:pane.record?.halo.wideOpacity??0;when:!!framePreview.item}
            Binding {target:framePreview.item?.surfaceItem??null;property:"chamferCut";value:pane.record?.surface.chamferCut??0;when:!!framePreview.item}
            Binding {target:framePreview.item?.surfaceItem??null;property:"ellipse";value:pane.record?.surface.ellipse??false;when:!!framePreview.item}
            Binding {target:framePreview.item?.surfaceItem??null;property:"polygonSides";value:pane.record?.surface.polygonSides??0;when:!!framePreview.item}
            Binding {target:framePreview.item?.surfaceItem??null;property:"starPoints";value:pane.record?.surface.starPoints??0;when:!!framePreview.item}
            Binding {target:framePreview.item?.surfaceItem??null;property:"starInner";value:pane.record?.surface.starInner??453;when:!!framePreview.item}
            Binding {target:framePreview.item?.surfaceItem??null;property:"starCurved";value:pane.record?.surface.starCurved??true;when:!!framePreview.item}
            ActionButton {
                objectName:"creationStationLoadoutActualButtonPreview"
                anchors.centerIn:parent;width:Math.min(110,parent.width);height:52
                visible:pane.moduleView&&!!pane.modulePaint;label:"CAPTURE"
                idleFillColor:pane.modulePaint?.fill??Colors.black;idleForegroundColor:pane.modulePaint?.ink??Colors.white
                idleBorderColor:pane.modulePaint?.border??Colors.white;idleBorderWidth:pane.modulePaint?.width??1
            }
            GohuText {
                anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right
                text:pane.moduleView?"CAPTURED BUTTON STATE":"FRAME SPECIMEN // NO WINDOW GEOMETRY OR CONTENT"
                color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight
            }
        }
        Flickable {
            id:scroll;anchors.left:preview.right;anchors.leftMargin:10;anchors.right:parent.right;anchors.rightMargin:bar.reservedExtent+2
            anchors.top:parent.top;anchors.bottom:parent.bottom
            contentWidth:width;contentHeight:content.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
            Column {
                id:content;width:scroll.width;spacing:5
                Row {
                    visible:pane.moduleView;height:visible?25:0;spacing:4
                    ModeButton {width:Math.min(150,scroll.width*.55);height:parent.height;textOnly:true;labelFontSize:10
                        labelText:pane.module?.id??"NO MODULE";onTriggered:pane.moduleIndex=(pane.moduleIndex+1)%pane.document.modules.length}
                    ModeButton {width:70;height:parent.height;textOnly:true;labelFontSize:10
                        labelText:["Idle","Hover","Press","Selected"][pane.stateIndex];onTriggered:pane.stateIndex=(pane.stateIndex+1)%4}
                }
                Repeater {
                    model:pane.framePaint?[{section:"fill",key:"opacity",label:"Fill opacity",max:1,step:.01},
                        {section:"border",key:"opacity",label:"Border opacity",max:1,step:.01},
                        {section:pane.record.variant==="projector"?"optical":"border",key:"width",label:"Border width",max:8,step:1},
                        {section:"surface",key:"radius",label:"Radius",max:40,step:1}]:
                        pane.frameGlow?(pane.record.optical?[{section:"optical",key:"outerStrength",label:"Outer spectrum",max:8,step:.1},{section:"optical",key:"innerStrength",label:"Inner spectrum",max:8,step:.1}]:
                        [{section:"halo",key:"closeSpread",label:"Close spread",max:32,step:1},{section:"halo",key:"closeOpacity",label:"Close opacity",max:1,step:.01},
                         {section:"halo",key:"wideSpread",label:"Wide spread",max:32,step:1},{section:"halo",key:"wideOpacity",label:"Wide opacity",max:1,step:.01}]):[]
                    Item {
                        required property var modelData
                        readonly property string actualKey:modelData.section==="optical"&&modelData.key==="width"?"borderWidth":modelData.key
                        readonly property real actual:pane.record?.[modelData.section]?.[actualKey]??0
                        width:content.width;height:26
                        GohuText {width:91;height:parent.height;text:modelData.label;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                        SelectorSlider {
                            objectName:"creationStationLoadoutFrame_"+modelData.section+"_"+actualKey
                            x:92;width:Math.max(1,parent.width-135);height:parent.height
                            selectorProfile:"step";horizontalLayout:true;minimumValue:0;maximumValue:modelData.max;valueStep:modelData.step
                            currentValue:Math.min(actual,modelData.max);accentColor:Colors.cyan
                            enabled:actual<=modelData.max&&(modelData.section!=="surface"||!(pane.record.surface.chamferCut||pane.record.surface.ellipse||pane.record.surface.polygonSides||pane.record.surface.starPoints))
                            onValueRequested:value=>pane.session.editLoadoutFrame(modelData.section,actualKey,value)
                        }
                        GohuText {anchors.right:parent.right;width:40;height:parent.height;text:String(Math.round(actual*100)/100);font.pixelSize:10;color:Colors.cyan;verticalAlignment:Text.AlignVCenter}
                    }
                }
                Flow {
                    id:paintChoices
                    width:content.width
                    visible:pane.framePaint||pane.frameGlow&&!pane.record?.optical
                    height:visible?implicitHeight:0;spacing:3
                    ModeButton {
                        width:60;height:24;textOnly:true;labelFontSize:9
                        labelText:pane.frameGlow?"Halo":pane.paintSection==="fill"?"Fill":"Border"
                        onTriggered:if(!pane.frameGlow)pane.paintSection=pane.paintSection==="fill"?"border":"fill"
                    }
                    Repeater {
                        model:parent.visible?Object.keys(pane.document.palette):[]
                        CreationStationSwatchButton {
                            swatchInk:pane.document.palette[modelData]
                            required property string modelData;width:17;height:24;label:""
                            acceptedButtons:Qt.LeftButton;idleForegroundColor:pane.document.palette[modelData];accentColor:pane.document.palette[modelData]
                            CreationStationColorSwatch {anchors.fill:parent;anchors.margins:1;ink:pane.document.palette[modelData]}
                            onLeftClicked:{
                                const section=pane.frameGlow?"halo":pane.paintSection==="border"&&pane.record.optical?"optical":pane.paintSection;
                                pane.session.editLoadoutFrame(section,section==="optical"?"borderColor":"color",pane.document.palette[modelData]);
                            }
                        }
                    }
                }
                GohuText {
                    objectName:"creationStationLoadoutModeReceipt";width:content.width;wrapMode:Text.Wrap
                    text:pane.summary();textFormat:Text.PlainText;font.pixelSize:10;color:Colors.white
                }
            }
        }
        NeonScrollBar {id:bar;flickable:scroll;geometryMode:"viewport";anchors.right:parent.right;anchors.top:scroll.top;anchors.bottom:scroll.bottom;visible:scrollable}
    }
}
