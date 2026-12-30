import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    property int phase:0
    property string before:""
    property string changed:""
    property string last:""
    property int actions:0
    property int inputTextStep:0
    property string geometryBefore:""
    property string geometryAfter:""
    function canvasSnapshot(c){return JSON.stringify(c.currentFormDocument.assembly);}
    function dragCanvas(name){
        const item=find(surface,name),overlay=find(surface,"creationStationCanvasTransform");
        if(!item||!overlay)return false;
        const loc=item.mapToItem(overlay,item.width/2,item.height/2);
        p.mousePress(overlay,loc.x,loc.y,Qt.LeftButton,Qt.NoModifier,20);
        p.mouseMove(overlay,loc.x+8,loc.y+5,20,Qt.LeftButton,Qt.NoModifier);
        p.mouseMove(overlay,loc.x+16,loc.y+10,20,Qt.LeftButton,Qt.NoModifier);
        p.mouseMove(overlay,loc.x+27,loc.y+14,20,Qt.LeftButton,Qt.NoModifier);
        p.mouseRelease(overlay,loc.x+27,loc.y+14,Qt.LeftButton,Qt.NoModifier,20);
        return true;
    }
    TestEvent {id:p}
    Window {
        id:window
        visible:true;width:1340;height:900
        CreationStationSurface {
            id:surface;x:30;y:105;width:1120;height:720;menuOpen:true
            // A focused native text field under the same editor root must
            // consume its own undo, never the active Palette history.
            TextInput {id:localText;x:32;y:20;width:180;height:26;z:100;visible:h.phase===6; color:"white"}
        }
        TextInput {id:outside;x:1130;y:30;width:150;height:28;color:"white"}
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const child of item.children||[]){const r=find(child,name);if(r)return r;}return null;}
    function check(ok,label){if(!ok){console.error("UNDO_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,f=.5){const item=find(surface,name);return !!item&&p.mouseClick(item,item.width*f,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function key(mod=Qt.ControlModifier){return p.keyClick(Qt.Key_Z,mod,0);}
    Timer {
        interval:200;repeat:true;running:true
        onTriggered:{
            const d=surface.paletteDraftLoader.item,c=surface.canvasDraftLoader.item,input=surface.inputDraftLoader.item;if(!d||!c||!input)return;
            switch(h.phase++){
            case 0:window.requestActivate();return;
            case 1:
                if(!h.check(h.click("creationStationSwatch_orange"),"actual swatch selection"))return;
                h.before=JSON.stringify(d.hsv);
                if(!h.check(h.click("creationStationHsvSlider_0",.64)&&d.canUndoEdit&&d.draftDirty,"actual Palette edit"))return;
                h.changed=JSON.stringify(d.hsv);h.actions=d.undoActions.length;
                if(!h.check(h.changed!==h.before&&h.key()&&JSON.stringify(d.hsv)===h.before&&!d.draftDirty,"Ctrl+Z exact last edit and clean state"))return;
                if(!h.check(h.key(Qt.ControlModifier|Qt.ShiftModifier)&&JSON.stringify(d.hsv)===h.changed&&d.draftDirty,"Ctrl+Shift+Z exact redo"))return;
                return;
            case 2:
                if(!h.check(h.click("creationStationHsvSlider_1",.41),"second real edit"))return;
                h.last=JSON.stringify(d.hsv);
                if(!h.check(h.key()&&JSON.stringify(d.hsv)===h.changed&&h.click("creationStationUndoSwatch")&&JSON.stringify(d.hsv)===h.before,"keyboard and Back use the same chronological history"))return;
                if(!h.check(h.click("creationStationRedoSwatch")&&JSON.stringify(d.hsv)===h.changed&&h.key(Qt.AltModifier)&&JSON.stringify(d.hsv)===h.last,"Forward and keyboard use same history"))return;
                return;
            case 3:
                if(!h.check(h.click("creationStationHsvSlider_2",.21)&&h.key()&&h.click("creationStationHsvSlider_2",.58)&&!d.canRedoEdit,"new real edit clears redo"))return;
                h.last=JSON.stringify(d.hsv);h.actions=d.undoActions.length;
                if(!h.check(h.click("creationStationMode_surface")&&h.key()&&JSON.stringify(d.hsv)===h.last&&d.undoActions.length===h.actions,"other menu does not undo Palette"))return;
                return;
            case 4:
                if(!h.check(h.click("creationStationMode_palette"),"return to Palette"))return;
                if(!h.check(p.mouseClick(outside,12,12,Qt.LeftButton,Qt.NoModifier,0)&&p.keyClick(Qt.Key_A,Qt.NoModifier,0)&&h.key()&&outside.text===""&&JSON.stringify(d.hsv)===h.last,"outside text retains native undo; no global shortcut"))return;
                return;
            case 5:
                // Phase increments before the field becomes visible.
                return;
            case 6:
                h.phase=6;
                if(!h.check(p.mouseClick(localText,12,12,Qt.LeftButton,Qt.NoModifier,0)&&p.keyClick(Qt.Key_B,Qt.NoModifier,0)&&localText.text.toLowerCase()==="b"&&h.key()&&localText.text===""&&JSON.stringify(d.hsv)===h.last,"focused child text consumes native undo"))return;
                if(!h.check(h.key()&&JSON.stringify(d.hsv)===h.last,"exhausted native text undo does not spill to Palette"))return;
                h.phase=7;return;
            case 7:
                if(!h.check(h.click("creationStationSwatch_orange")&&h.key()&&JSON.stringify(d.hsv)!==h.last,"keyboard scope resumes on Palette focus"))return;
                if(!h.check(h.click("creationStationMode_surface"),"enter actual Canvas"))return;
                return;
            case 8:
                h.geometryBefore=h.canvasSnapshot(c);h.actions=c.editHistory.current.undo.length;
                if(!h.check(h.dragCanvas("canvasTransformMove_base"),"actual multi-move Canvas gesture"))return;
                return;
            case 9:
                h.geometryAfter=h.canvasSnapshot(c);
                if(!h.check(h.geometryAfter!==h.geometryBefore&&c.editHistory.current.undo.length===h.actions+1&&c.formDirty,"one Canvas drag is one action"))return;
                if(!h.check(h.key()&&h.canvasSnapshot(c)===h.geometryBefore&&!c.formDirty&&h.key(Qt.AltModifier)&&h.canvasSnapshot(c)===h.geometryAfter,"Canvas direct gesture keyboard undo / redo exact"))return;
                if(!h.check(h.click("creationStationCanvasAddShape")&&c.shapes.length===2&&c.selectedShapeId!=="base","actual shape add"))return;
                return;
            case 10:
                if(!h.check(h.click("creationStationCanvasHistoryUndo")&&c.shapes.length===1&&h.click("creationStationCanvasHistoryRedo")&&c.shapes.length===2,"Canvas shared history buttons and identity"))return;
                return;
            case 11:
                h.actions=c.editHistory.current.undo.length;
                const clicked=h.click("creationStationCanvasShape_base");
                if(!h.check(clicked&&c.selectedShapeId==="base"&&c.editHistory.current.undo.length===h.actions,"selection is not authored edit "+[clicked,c.selectedShapeId,c.editHistory.current.undo.length,h.actions]))return;
                if(!h.check(h.click("creationStationCanvasMode_layers"),"Positive route"))return;
                return;
            case 12:
                if(!h.check(h.click("creationStationPositiveAddLayer")&&c.positiveLayers.length===1,"actual Positive layer add"))return;
                if(!h.check(h.click("creationStationCanvasHistoryUndo")&&c.positiveLayers.length===0&&h.click("creationStationCanvasHistoryRedo")&&c.positiveLayers.length===1,"Positive shares exact Form owner history"))return;
                if(!h.check(h.click("creationStationCanvasMode_holes"),"Negative route"))return;
                return;
            case 13:
                if(!h.check(h.click("creationStationNegativeAddHole")&&c.negativeHoles.length===1,"actual Negative hole add"))return;
                if(!h.check(h.click("creationStationCanvasHistoryUndo")&&c.negativeHoles.length===0&&h.click("creationStationCanvasHistoryRedo")&&c.negativeHoles.length===1,"Negative shares Form history"))return;
                if(!h.check(h.click("creationStationCanvasMode_format"),"Format route"))return;
                return;
            case 14:
                if(!h.check(h.click("creationStationFormatDividerToggle")&&!!c.selectedShape.format,"actual Format divider edit"))return;
                if(!h.check(h.click("creationStationCanvasHistoryUndo")&&!c.selectedShape.format&&h.click("creationStationCanvasHistoryRedo")&&!!c.selectedShape.format,"Format exact undo and redo"))return;
                if(!h.check(c.newBlankForm()&&!c.canUndoEdit&&!c.canRedoEdit&&!c.formDirty,"new Form source clears history"))return;
                if(!h.check(h.click("creationStationMode_actions"),"Machine route"))return;
                return;
            case 15:
                if(!h.check(h.click("creationStationMachineMode_input"),"open Input actual route"))return;
                return;
            case 16:{
                // Qt's native text focus, insertion and undo must each settle
                // through the actual event loop, not a chained zero-delay click.
                const editor=h.find(surface,"creationStationInputEditor");
                switch(h.inputTextStep++){
                case 0:
                    h.before=JSON.stringify(input.spec);
                    if(!h.check(h.click("creationStationInputSlider_radius",.7)&&input.canUndoEdit&&JSON.stringify(input.spec)!==h.before,"actual Input geometry history"))return;
                    h.changed=JSON.stringify(input.spec);
                    if(!h.check(h.key()&&JSON.stringify(input.spec)===h.before&&h.key(Qt.ControlModifier|Qt.ShiftModifier)&&JSON.stringify(input.spec)===h.changed,"Input exact keyboard history"))return;
                    break;
                case 1:
                    if(!h.check(editor&&h.click("creationStationInputEditor"),"Input native text actual pointer"))return;
                    break;
                case 2:
                    if(!h.check(editor&&editor.activeFocus&&input.text===""&&p.keyClick(Qt.Key_C,Qt.NoModifier,0),"Input native text owns focus and receives key"))return;
                    break;
                case 3:
                    if(!h.check(editor&&editor.activeFocus&&input.text.toLowerCase()==="c"&&JSON.stringify(input.spec)===h.changed&&h.key(),"Input native text undo key with authored history unchanged"))return;
                    break;
                case 4:
                    if(!h.check(editor&&editor.activeFocus&&input.text===""&&JSON.stringify(input.spec)===h.changed,"Input native text undo is independent"))return;
                    if(!h.check(h.key(),"Input exhausted native undo key"))return;
                    break;
                case 5:
                    if(!h.check(input.text===""&&JSON.stringify(input.spec)===h.changed,"Input exhausted native undo does not spill into authored history"))return;
                    if(!h.check(h.click("creationStationInputFamily_search")&&!input.canUndoEdit&&h.click("creationStationInputFamily_prompt")&&input.canUndoEdit,"Input histories independent per preset"))return;
                    return;
                }
                h.phase=16;
                return;
            }
            case 17:{
                const pane=h.find(surface,"creationStationInputPane"),w=h.find(pane,"creationStationInputWorkspace"),button=h.find(pane,"creationStationInputHistoryUndo");
                w.contentY=Math.max(0,Math.min(w.contentHeight-w.height,button.mapToItem(w.contentItem,0,0).y-w.height/2));
                return;
            }
            case 18:
                if(!h.check(h.click("creationStationInputHistoryUndo")&&JSON.stringify(input.spec)===h.before&&h.click("creationStationInputHistoryRedo")&&JSON.stringify(input.spec)===h.changed,"Input visible shared Back and Forward"))return;
                h.before=input.buttonStyle("submit").label;h.actions=input.editHistory.current.undo.length;
                {
                    const pane=h.find(surface,"creationStationInputPane"),w=h.find(pane,"creationStationInputWorkspace"),field=h.find(pane,"creationStationInputRoleLabel");
                    w.contentY=Math.max(0,Math.min(w.contentHeight-w.height,field.mapToItem(w.contentItem,0,0).y-w.height/2));
                }
                return;
            case 19:
                if(!h.check(h.click("creationStationInputRoleLabel")&&p.keyClick(Qt.Key_A,Qt.ControlModifier,0)&&p.keyClick(Qt.Key_P,Qt.NoModifier,0)&&p.keyClick(Qt.Key_Q,Qt.NoModifier,0)
                    &&input.buttonStyle("submit").label.toLowerCase()==="pq"&&input.editHistory.current.undo.length===h.actions,"real authored typing coalesces until focus leaves"))return;
                if(!h.check(h.click("creationStationInputRole_slot")&&input.editHistory.current.undo.length===h.actions+1,"label focus session commits one action"))return;
                if(!h.check(h.key()&&input.buttonStyle("submit").label===h.before&&h.key(Qt.AltModifier)&&input.buttonStyle("submit").label.toLowerCase()==="pq","authored label exact editor undo and redo"))return;
                if(!h.check(h.click("creationStationMachineMode_universal"),"Universal route"))return;
                return;
            case 20:
                h.before=JSON.stringify(surface.universalStateDraft);
                if(!h.check(h.click("creationStationUniversalInk_blue")&&JSON.stringify(surface.universalStateDraft)!==h.before&&surface.universalUndoOwner.canUndoEdit,"actual Universal ink edit"))return;
                h.changed=JSON.stringify(surface.universalStateDraft);
                if(!h.check(h.key()&&JSON.stringify(surface.universalStateDraft)===h.before&&h.key(Qt.AltModifier)&&JSON.stringify(surface.universalStateDraft)===h.changed,"Universal exact keyboard history"))return;
                if(!h.check(h.click("creationStationUniversalDimension_plus")&&surface.universalDimensionsDraft.close===35,"actual Universal dimension edit"))return;
                if(!h.check(h.click("creationStationUniversalHistoryUndo")&&!surface.universalDimensionsDraft.close&&JSON.stringify(surface.universalStateDraft)===h.changed&&h.click("creationStationUniversalHistoryRedo")&&surface.universalDimensionsDraft.close===35,"Universal dimension and ink same chronology"))return;
                if(!h.check(h.click("creationStationMachineMode_telemetry"),"Telemetry route"))return;
                return;
            case 21:{
                const t=surface.telemetryDraftLoader.item;
                h.before=JSON.stringify(t.style);
                if(!h.check(h.click("creationStationTelemetryParameter_lineWidth",.72)&&t.canUndoEdit&&JSON.stringify(t.style)!==h.before,"actual Telemetry style edit"))return;
                h.changed=JSON.stringify(t.style);const phase=t.phase;
                if(!h.check(h.click("creationStationTelemetryNext")&&t.phase!==phase,"synthetic observation advances"))return;
                const later=t.phase;
                if(!h.check(h.click("creationStationTelemetryHistoryUndo")&&JSON.stringify(t.style)===h.before&&t.phase===later&&h.click("creationStationTelemetryHistoryRedo")&&JSON.stringify(t.style)===h.changed&&t.phase===later,"Telemetry history excludes observation phase"))return;
                if(!h.check(h.click("creationStationMode_textures"),"Magick route"))return;
                return;
            }
            case 22:
                if(!h.check(h.click("creationStationMagickMode_effects"),"FX route"))return;
                return;
            case 23:
                if(!h.check(h.click("creationStationFxSource_studio"),"Animation studio actual route"))return;
                return;
            case 24:{
                const a=surface.animationDraftLoader.item;
                h.before=JSON.stringify(a.recipe);
                if(!h.check(h.click("creationStationAnimationDuration",.68)&&a.canUndoEdit&&JSON.stringify(a.recipe)!==h.before,"actual Animation duration edit"))return;
                h.changed=JSON.stringify(a.recipe);
                if(!h.check(h.key()&&JSON.stringify(a.recipe)===h.before&&h.key(Qt.AltModifier)&&JSON.stringify(a.recipe)===h.changed,"Animation keyboard exact recipe history"))return;
                if(!h.check(h.click("creationStationFxSource_sway-default")&&!surface.activeUndoOwner&&h.key()&&JSON.stringify(a.recipe)===h.changed,"read-only source cannot undo hidden studio"))return;
                if(!h.check(h.click("creationStationEffectMode_glow"),"Glow route"))return;
                return;
            }
            case 25:
                if(!h.check(h.click("creationStationFxSource_effects-studio"),"Effects studio actual route"))return;
                return;
            case 26:{
                const e=surface.effectsDraftLoader.item;
                h.before=JSON.stringify(e.recipe);
                if(!h.check(h.click("creationStationEffectsParameter_spread",.65)&&e.canUndoEdit&&JSON.stringify(e.recipe)!==h.before,"actual Effects parameter edit"))return;
                h.changed=JSON.stringify(e.recipe);
                if(!h.check(h.key()&&JSON.stringify(e.recipe)===h.before&&h.key(Qt.ControlModifier|Qt.ShiftModifier)&&JSON.stringify(e.recipe)===h.changed,"Effects keyboard exact recipe history"))return;
                if(!h.check(h.click("creationStationFxHistoryUndo")&&JSON.stringify(e.recipe)===h.before&&h.click("creationStationFxHistoryRedo")&&JSON.stringify(e.recipe)===h.changed,"Effects shared visible Back/Forward"))return;
                if(!h.check(!e.soundArmed&&h.click("creationStationEffectMode_wear"),"Wear route, sound remains disarmed"))return;
                return;
            }
            case 27:
                if(!h.check(h.click("creationStationFxSource_wear-study"),"Wear Study actual route"))return;
                return;
            case 28:{
                const w=surface.wearDraftLoader.item,touch=h.find(surface,"creationStationWearTouch");
                h.before=JSON.stringify(w.exposure);h.actions=w.editHistory.current.undo.length;
                p.mousePress(touch,touch.width*.4,touch.height*.4,Qt.LeftButton,Qt.NoModifier,20);
                p.mouseMove(touch,touch.width*.5,touch.height*.45,20,Qt.LeftButton,Qt.NoModifier);
                p.mouseMove(touch,touch.width*.6,touch.height*.55,20,Qt.LeftButton,Qt.NoModifier);
                p.mouseRelease(touch,touch.width*.6,touch.height*.55,Qt.LeftButton,Qt.NoModifier,20);
                h.changed=JSON.stringify(w.exposure);
                if(!h.check(h.changed!==h.before&&w.editHistory.current.undo.length===h.actions+1,"manual Wear stroke one action"))return;
                if(!h.check(h.key()&&JSON.stringify(w.exposure)===h.before&&h.key(Qt.AltModifier)&&JSON.stringify(w.exposure)===h.changed,"Wear exact actual exposure undo redo"))return;
                if(!h.check(h.click("creationStationWearHistoryUndo")&&JSON.stringify(w.exposure)===h.before&&h.click("creationStationWearHistoryRedo")&&JSON.stringify(w.exposure)===h.changed,"Wear actual visible history buttons"))return;
                if(!h.check(h.click("creationStationWearMaterial_fur")&&!w.canUndoEdit&&h.click("creationStationWearMaterial_plastic")&&w.canUndoEdit,"Wear independent material states"))return;
                if(!h.check(h.click("creationStationMagickMode_fonts"),"Fonts route"))return;
                return;
            }
            case 29:{
                const f=surface.fontDraftLoader.item,t=surface.typographySessionLoader.item;
                h.before=JSON.stringify(t.captureAuthoring());
                if(!h.check(h.click("creationStationFontControl_size",.73)&&t.canUndoEdit&&JSON.stringify(t.captureAuthoring())!==h.before,"actual Fonts size edit"))return;
                h.changed=JSON.stringify(t.captureAuthoring());
                if(!h.check(h.key()&&JSON.stringify(t.captureAuthoring())===h.before&&h.key(Qt.ControlModifier|Qt.ShiftModifier)&&JSON.stringify(t.captureAuthoring())===h.changed,"Fonts exact keyboard typography history"))return;
                if(!h.check(h.click("creationStationFontRow_1")&&surface.selectedFontFamily!=="","actual installed family edit"))return;
                return;
            }
            case 30:{
                const t=surface.typographySessionLoader.item;
                if(!h.check(h.click("creationStationFontHistoryUndo")&&surface.selectedFontFamily===""&&JSON.stringify(t.captureAuthoring())===h.changed&&h.click("creationStationFontHistoryRedo")&&surface.selectedFontFamily!=="","Fonts shared buttons restore family identity"))return;
                if(!h.check(h.click("creationStationMagickMode_effects"),"return FX route"))return;
                return;
            }
            case 31:
                if(!h.check(h.click("creationStationEffectMode_interaction"),"Interaction route"))return;
                return;
            case 32:{
                const interaction=h.find(surface,"creationStationInteractionPane");
                h.before=JSON.stringify(interaction.recipe);
                if(!h.check(h.click("interactionDuration",.6)&&interaction.canUndoEdit&&JSON.stringify(interaction.recipe)!==h.before&&interaction.applied.edges["hover-enter"].durationMs===interaction.recipe.edges["hover-enter"].durationMs,"actual local interaction transition edit"))return;
                h.changed=JSON.stringify(interaction.recipe);
                if(!h.check(h.key()&&JSON.stringify(interaction.recipe)===h.before&&h.key(Qt.AltModifier)&&JSON.stringify(interaction.recipe)===h.changed,"Interaction exact keyboard recipe history"))return;
                if(!h.check(h.click("creationStationInteractionHistoryUndo")&&JSON.stringify(interaction.recipe)===h.before&&h.click("creationStationInteractionHistoryRedo")&&JSON.stringify(interaction.recipe)===h.changed,"Interaction visible shared history"))return;
                if(!h.check(!surface.archiveOwner,"no archive or apply owner"))return;
                console.info("UNDO_NATIVE_PASS palette=1 text=1 scoped=1 shared_history=1 alt_redo=1 canvas=1 transform=1 positive=1 negative=1 format=1 input=1 authored_text=1 universal=1 telemetry=1 animation=1 effects=1 wear=1 fonts=1 interaction=1");
                Qt.quit();return;
            }
            }
        }
    }
}
