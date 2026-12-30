import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id:h
    TestEvent {id:pointer}
    Window {
        visible:true;width:1340;height:900
        CreationStationSurface {id:surface;x:30;y:60;width:1120;height:650;menuOpen:true}
    }
    property int step:0
    property int ticks:0
    property bool capturing:false
    property real pausedAt:0
    property var savedRecipe:null
    property string palette:""
    property string geometry:""
    function find(item,name){
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children||[]){const value=find(child,name);if(value)return value;}
        return null;
    }
    function item(name){return find(surface,name);}
    function check(ok,label){if(!ok){console.error("EFFECTS_STUDIO_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,fraction=.5){
        const v=item(name);return !!v&&pointer.mouseClick(v,v.width*fraction,v.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function capture(name){
        const stage=item("creationStationEffectsStage");capturing=true;
        if(!stage.grabToImage(result=>{
            if(!h.check(result.saveToFile(Quickshell.env("PA_FX_OUT")+"/"+name+".png"),"save "+name))return;
            h.capturing=false;h.step++;
        }))check(false,"grab "+name);
    }
    function geo(){return JSON.stringify([surface.x,surface.y,surface.width,surface.height]);}
    function pal(){return JSON.stringify(surface.paletteDraftLoader.item.document);}
    Timer {
        repeat:true;running:true;interval:180
        onTriggered:{
            if(++h.ticks>140){h.check(false,"timeout "+h.step);return;}
            if(h.capturing)return;
            const d=surface.effectsDraftLoader.item,a=surface.animationDraftLoader.item;
            switch(h.step){
            case 0:h.palette=h.pal();h.geometry=h.geo();if(!h.check(h.click("creationStationMode_textures"),"Magick pointer"))return;h.step++;return;
            case 1:if(!h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))return;h.step++;return;
            case 2:if(!h.check(h.click("creationStationEffectMode_glow"),"Glow pointer"))return;h.step++;return;
            case 3:if(!h.check(h.click("creationStationFxSource_effects-studio"),"Effects Studio pointer"))return;h.step++;return;
            case 4:
                if(!h.check(d&&a&&h.item("creationStationEffectsActor")&&d.recipe.glow.enabled&&!d.recipe.flash.enabled,"real local studio"))return;
                h.capture("start");return;
            case 5:if(!h.check(h.click("creationStationEffectsParameter_opacity",.88)&&h.click("creationStationEffectsLayer_flash"),"actual glow edit + Flash selector"))return;h.step++;return;
            case 6:if(!h.check(d.recipe.glow.opacity>650&&h.click("creationStationEffectsEnabled"),"glow independent, enable flash"))return;h.step++;return;
            case 7:if(!h.check(d.recipe.flash.enabled&&h.click("creationStationEffectsLayer_glitter"),"glitter selector"))return;h.step++;return;
            case 8:if(!h.check(h.click("creationStationEffectsEnabled")&&h.click("creationStationEffectsParameter_count",.90),"enable and edit glitter count"))return;h.step++;return;
            case 9:if(!h.check(d.recipe.glitter.enabled&&d.recipe.glitter.count>5&&d.scrub(150),"composed pulse"))return;h.step++;return;
            case 10:
                if(!h.check(h.item("creationStationEffectsFlash").opacity>0&&h.item("creationStationEffectsStar_0").opacity>0,"native flash and glint opacity"))return;
                h.capture("scrub");return;
            case 11:
                if(!h.check(h.click("creationStationEffectsSync")&&d.synchronizedClock,"animation clock opt-in"))return;
                if(!h.check(a.setDuration(2100)&&a.selectTrack("rotation")&&a.scrub(500)&&a.addKey()&&a.setKeyValue(62)&&d.scrub(1050),"single shared clock and motion"))return;
                h.step++;return;
            case 12:
                if(!h.check(Math.abs(h.item("creationStationEffectsActor").rotation-62)<.01&&a.elapsedMs===1050&&d.previewTime===1050,"actual synced animation transform"))return;
                h.savedRecipe=JSON.stringify(d.recipe);
                if(!h.check(h.click("creationStationEffectMode_glitter"),"switch same draft to Glitter"))return;h.step++;return;
            case 13:if(!h.check(!d.playing&&h.click("creationStationFxSource_effects-studio"),"preview unload and same studio source"))return;h.step++;return;
            case 14:
                if(!h.check(JSON.stringify(d.recipe)===h.savedRecipe&&h.geo()===h.geometry&&h.pal()===h.palette&&d.synchronizedClock,"retained effect recipe and no live geometry/palette mutation"))return;
                if(!h.check(h.click("creationStationEffectsLayer_sound"),"actual sound layer pointer"))return;h.step++;return;
            case 15:
                if(!h.check(h.click("creationStationEffectsEnabled")&&h.click("creationStationEffectsTone_press")&&h.click("creationStationEffectsSoundArm"),"explicit sound layer and arm"))return;
                if(!h.check(d.scrub(500),"silent scrub across cue"))return;h.step++;return;
            case 16:
                if(!h.check(h.item("creationStationFxSoundAudition")&&h.item("creationStationFxSoundAudition").requestId===""&&d.scrub(0)&&h.click("creationStationEffectsPlay"),"silent scrub then explicit play"))return;h.step++;return;
            case 17:
                if(!d.cuePlayed)return;
                if(!h.check(h.item("creationStationFxSoundAudition").requestId.length>0&&h.click("creationStationEffectsPlay"),"actual H7 owner request and pause"))return;
                if(!h.check(h.click("creationStationEffectsLayer_wear"),"Wear layer pointer"))return;h.step++;return;
            case 18:
                if(!h.check(h.click("creationStationEffectsEnabled")&&d.scrub(540),"actual Wear timeline enable and scrub"))return;h.step++;return;
            case 19:{
                const wear=h.item("creationStationEffectsWearSpecimen");
                if(!h.check(wear&&wear.totalWear>0,"actual simulated material wear"))return;
                h.pausedAt=wear.totalWear;d.scrub(1080);h.step++;return;
            }
            case 20:
                if(!h.check(h.item("creationStationEffectsWearSpecimen").totalWear<h.pausedAt,"simulated recovery reduces exposure"))return;
                if(!h.check(h.click("creationStationEffectMode_wear"),"independent Wear menu pointer"))return;
                h.step++;return;
            case 21:{
                const w=surface.wearDraftLoader.item;
                if(!h.check(w&&!d.playing&&!d.soundArmed,"retired sound arm and timeline"))return;
                w.sampleWear();const original=JSON.stringify(w.exposure);
                w.setSimulation(true);w.scrubSimulation(12);
                if(!h.check(w.totalWear>0&&JSON.stringify(w.exposure)===original&&!w.press(.5,.5),"separate deterministic Wear study, manual grid preserved"))return;
                w.scrubSimulation(60);if(!h.check(w.totalWear===0&&JSON.stringify(w.exposure)===original,"long recovery without manual mutation"))return;
                w.setSimulation(false);if(!h.check(JSON.stringify(w.exposure)===original&&w.totalWear>0,"manual exposure restored"))return;
                console.info("EFFECTS_STUDIO_NATIVE_PASS glow=1 flash=1 glitter=1 clock=1 sound_cue=1 wear_time=1 isolation=1");Qt.quit();return;
            }
            }
        }
    }
}
