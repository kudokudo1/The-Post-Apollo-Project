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
    function check(ok,label){if(!ok){console.error("ANIMATION_STUDIO_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,fraction=.5){
        const v=item(name);return !!v&&pointer.mouseClick(v,v.width*fraction,v.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    function capture(name){
        const stage=item("creationStationAnimationStage");capturing=true;
        if(!stage.grabToImage(result=>{
            if(!h.check(result.saveToFile(Quickshell.env("PA_ANIM_OUT")+"/"+name+".png"),"save "+name))return;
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
            const d=surface.animationDraftLoader.item,actor=h.item("creationStationAnimationActor");
            switch(h.step){
            case 0:
                h.palette=h.pal();h.geometry=h.geo();
                if(!h.check(!d&&h.click("creationStationMode_textures"),"Magick pointer / lazy draft"))return;
                h.step++;return;
            case 1:
                if(!h.check(h.click("creationStationMagickMode_effects"),"actual FX pointer"))return;
                h.step++;return;
            case 2:
                if(!h.check(!d&&h.click("creationStationFxSource_studio"),"actual studio catalog pointer"))return;
                h.step++;return;
            case 3:
                if(!h.check(d&&actor&&d.recipe.durationMs===1000&&actor.opacity===0,"actual local studio mounts, original actor invisible"))return;
                h.capture("start");return;
            case 4:
                if(!h.check(h.click("creationStationAnimationScrub",.52),"actual scrub pointer"))return;
                h.step++;return;
            case 5:
                if(!h.check(d.playhead>200&&d.playhead<800&&actor.opacity>0&&actor.opacity<1
                    &&actor.scale>.8&&actor.scale<1,"actual scrub drives native visual properties"))return;
                h.capture("scrub");return;
            case 6:
                if(!h.check(h.click("creationStationAnimationAddKey"),"actual Add key pointer"))return;
                h.step++;return;
            case 7:
                if(!h.check(d.keys.length===3&&d.canRemove&&d.selectedTime>0&&d.selectedTime<1000&&h.click("creationStationAnimationKeyValue",.15),"interior key selected, edit value"))return;
                h.step++;return;
            case 8:
                if(!h.check(d.selectedKey.value<500&&Math.abs(actor.opacity-d.selectedKey.value/1000)<.01
                    &&h.click("creationStationAnimationEase_hold"),"actual opacity edit and native actor readback"))return;
                h.step++;return;
            case 9:
                if(!h.check(d.selectedKey.easing==="hold"&&h.click("creationStationAnimationTrack_rotation"),"independent rotation track"))return;
                h.step++;return;
            case 10:
                if(!h.check(d.selectedTrack==="rotation"&&d.keys.length===2&&h.click("creationStationAnimationScrub",.55),"rotation timeline scrub"))return;
                h.step++;return;
            case 11:
                if(!h.check(h.click("creationStationAnimationAddKey"),"rotation Add key pointer"))return;
                h.step++;return;
            case 12:
                if(!h.check(d.keys.length===3&&h.click("creationStationAnimationKeyValue",.78),"rotation value actual pointer"))return;
                h.step++;return;
            case 13:
                if(!h.check(d.selectedKey.value>30&&Math.abs(actor.rotation-d.selectedKey.value)<.01
                    &&d.recipe.tracks.opacity.length===3&&h.click("creationStationAnimationKeyTime",.28),"rotation native transform independent of opacity, move key time"))return;
                h.step++;return;
            case 14:
                if(!h.check(d.selectedTime<500&&d.selectedTime>0&&h.click("creationStationAnimationDuration",.7),"actual key time and duration controls"))return;
                h.step++;return;
            case 15:
                if(!h.check(d.recipe.durationMs>2000&&h.click("creationStationAnimationStop")&&h.click("creationStationAnimationPlay"),"actual restart and play"))return;
                h.step++;return;
            case 16:
                if(!h.check(d.playing&&d.playhead>0&&h.click("creationStationAnimationPlay"),"actual Play advances and Pause pointer"))return;
                h.pausedAt=d.playhead;h.step++;return;
            case 17:
                if(!h.check(!d.playing&&Math.abs(d.playhead-h.pausedAt)<1&&h.click("creationStationAnimationRemoveKey"),"paused time stable, actual remove key"))return;
                h.step++;return;
            case 18:
                if(!h.check(d.keys.length===2&&!d.canRemove&&d.recipe.tracks.opacity.length===3,"remove interior only preserves other track"))return;
                h.savedRecipe=JSON.stringify(d.recipe);
                surface.width=320;surface.height=280;
                h.step++;return;
            case 19:{
                const work=h.item("creationStationFxWorkspace"),v=h.item("creationStationAnimationVerticalScrollbar"),x=h.item("creationStationAnimationHorizontalScrollbar");
                if(!h.check(work.contentWidth>=840&&work.contentHeight>=414&&v.visible&&x.visible,"compact workspace owns both scroll gutters"))return;
                if(!h.check(pointer.mouseClick(v,v.width/2,v.height-3,Qt.LeftButton,Qt.NoModifier,0),"actual vertical scroll pointer"))return;
                h.step++;return;
            }
            case 20:{
                const work=h.item("creationStationFxWorkspace"),x=h.item("creationStationAnimationHorizontalScrollbar");
                if(!h.check(work.contentY>0&&pointer.mouseClick(x,x.width-3,x.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual horizontal scroll pointer"))return;
                h.step++;return;
            }
            case 21:
                if(!h.check(h.item("creationStationFxWorkspace").contentX>0,"both studio rails move viewport"))return;
                surface.width=1120;surface.height=650;h.step++;return;
            case 22:
                if(!h.check(h.click("creationStationEffectEvent_close"),"context Close pointer"))return;
                h.step++;return;
            case 23:
                if(!h.check(!h.item("creationStationAnimationStudio")&&!d.playing&&JSON.stringify(d.recipe)===h.savedRecipe
                    &&h.click("creationStationFxSource_studio"),"context switch retires preview but preserves local draft"))return;
                h.step++;return;
            case 24:
                if(!h.check(h.item("creationStationAnimationStudio")&&JSON.stringify(d.recipe)===h.savedRecipe
                    &&h.geo()===h.geometry&&h.pal()===h.palette,"studio recipe retained, no geometry/palette writes"))return;
                console.info("ANIMATION_STUDIO_NATIVE_PASS keys=1 easing=1 rotation=1 duration=1 play_pause=1 scroll=1 isolation=1");
                Qt.quit();return;
            }
        }
    }
}
