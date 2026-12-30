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
    function check(ok,label){if(!ok){console.error("ANIMATION_UNIFIED_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,fraction=.5){
        if(name.startsWith("creationStationFxSource_")){
            const pane=item("creationStationMagickEffectsSections"),list=item("creationStationFxCatalogList");
            const index=pane?.sources.findIndex(r=>"creationStationFxSource_"+r.id===name)??-1;
            if(index>=0&&list){list.positionViewAtIndex(index,ListView.Contain);list.forceLayout();}
        }
        const v=item(name);return !!v&&pointer.mouseClick(v,v.width*fraction,v.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function capture(name){
        const stage=item("creationStationAnimationStage");capturing=true;
        if(!stage.grabToImage(result=>{
            if(!h.check(result.saveToFile(Quickshell.env("PA_ANIM_UNIFIED_OUT")+"/"+name+".png"),"save "+name))return;
            h.capturing=false;h.step++;
        }))check(false,"grab "+name);
    }
    function geo(){return JSON.stringify([surface.x,surface.y,surface.width,surface.height]);}
    function pal(){return JSON.stringify(surface.paletteDraftLoader.item.document);}
    Timer {
        repeat:true;running:true;interval:170
        onTriggered:{
            if(++h.ticks>140){h.check(false,"timeout "+h.step);return;}
            if(h.capturing)return;
            const d=surface.animationDraftLoader.item,e=surface.effectsDraftLoader.item,studio=h.item("creationStationAnimationStudio");
            switch(h.step){
            case 0:h.palette=h.pal();h.geometry=h.geo();if(!h.check(h.click("creationStationMode_textures"),"Magick pointer"))return;h.step++;return;
            case 1:if(!h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))return;h.step++;return;
            case 2:if(!h.check(h.click("creationStationFxSource_sway-crt"),"direct built-in source pointer"))return;h.step++;return;
            case 3:
                if(!h.check(studio&&studio.sourceMode&&h.item("creationStationAnimationStage")&&h.item("creationStationFxMotionRectangle").height===1&&!h.item("creationStationAnimationCopySource").enabled,"CRT common stage, exact line, no false copy"))return;
                h.capture("start");return;
            case 4:if(!h.check(h.click("creationStationAnimationScrub",.52),"common scrub pointer"))return;h.step++;return;
            case 5:
                if(!h.check(h.item("creationStationFxMotionRectangle").height>1&&studio.sourcePlayhead>200&&studio.sourcePlayhead<800,"actual CRT source updates on same timeline"))return;
                h.capture("scrub");return;
            case 6:if(!h.check(h.click("creationStationFxSource_weather-motion"),"actual Weather source direct pointer"))return;h.step++;return;
            case 7:
                if(!h.check(studio.sourceMode&&!h.item("creationStationAnimationScrub").enabled&&!h.item("creationStationAnimationCopySource").enabled&&h.click("creationStationFxWeatherPlay"),"same stage actual Weather playback; unsupported seek/copy disabled"))return;h.step++;return;
            case 8:
                if(!h.check(h.item("creationStationFxWeatherSpecimen").weatherService.tempF==="82"&&h.click("creationStationFxSource_sway-default"),"actual Weather data input and Default source"))return;h.step++;return;
            case 9:
                if(!h.check(h.item("creationStationAnimationCopySource").enabled&&h.click("creationStationAnimationCopySource"),"explicit representable source copy"))return;h.step++;return;
            case 10:
                if(!h.check(studio&&!studio.sourceMode&&d.dirty&&d.recipe.durationMs===250&&d.factoryOrigin.id==="sway-default"&&d.currentDocument.version===2&&h.click("creationStationFxSource_sway-inherit"),"editable copy with retained receipt, inspect another source"))return;
                h.savedRecipe=JSON.stringify(d.recipe);h.step++;return;
            case 11:
                if(!h.check(studio.sourceMode&&!h.item("creationStationAnimationCopySource").enabled&&JSON.stringify(d.recipe)===h.savedRecipe&&h.click("creationStationFxStudioEntry"),"dirty recipe retained; global Studio button returns"))return;
                h.step++;return;
            case 12:
                if(!h.check(!studio.sourceMode&&d.dirty&&h.click("creationStationEffectMode_sound"),"authored draft preserved; Sound category"))return;
                h.step++;return;
            case 13:if(!h.check(h.click("creationStationFxStudioEntry"),"sound Studio explicit pointer"))return;h.step++;return;
            case 14:
                if(!h.check(e&&h.item("creationStationEffectsStudio")&&e.selectedEffect==="sound"&&h.click("creationStationEffectMode_glow"),"same FX draft sound focus"))return;h.step++;return;
            case 15:if(!h.check(h.click("creationStationFxStudioEntry"),"Glow Studio explicit pointer"))return;h.step++;return;
            case 16:if(!h.check(e.selectedEffect==="glow"&&h.click("creationStationEffectMode_glitter"),"Glow focus"))return;h.step++;return;
            case 17:if(!h.check(h.click("creationStationFxStudioEntry"),"Glitter Studio explicit pointer"))return;h.step++;return;
            case 18:if(!h.check(e.selectedEffect==="glitter"&&h.click("creationStationEffectMode_wear"),"Glitter focus; Wear category"))return;h.step++;return;
            case 19:if(!h.check(h.item("creationStationWearPane")&&h.click("creationStationFxStudioEntry"),"Wear Study plus explicit Studio"))return;h.step++;return;
            case 20:
                if(!h.check(h.item("creationStationEffectsStudio")&&e.selectedEffect==="wear"&&h.click("creationStationFxStudioEntry"),"Wear timeline focus; Study return"))return;h.step++;return;
            case 21:
                if(!h.check(h.item("creationStationWearPane")&&h.geo()===h.geometry&&h.pal()===h.palette&&JSON.stringify(d.recipe)===h.savedRecipe,"separate wear study retained; no palette or geometry writes"))return;
                console.info("ANIMATION_UNIFIED_NATIVE_PASS stock=1 crt=1 weather=1 copy=1 dirty=1 all_fx_studio=1");Qt.quit();return;
            }
        }
    }
}
