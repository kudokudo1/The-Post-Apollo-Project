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
    function check(ok,label){if(!ok){console.error("INTERACTION_ROUTE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,fraction=.5){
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
        repeat:true;running:true;interval:180
        onTriggered:{
            if(++h.ticks>140){h.check(false,"timeout "+h.step);return;}
            const p=h.item("creationStationInteractionPane"),button=h.item("interactionPreviewButton");
            switch(h.step){
            case 0:h.palette=h.pal();h.geometry=h.geo();if(!h.check(h.click("creationStationMode_textures"),"Magick actual pointer"))return;h.step++;return;
            case 1:if(!h.check(h.click("creationStationMagickMode_effects"),"FX actual pointer"))return;h.step++;return;
            case 2:if(!h.check(!p&&h.click("creationStationEffectMode_interaction"),"sixth lazy Interaction category"))return;h.step++;return;
            case 3:
                if(!h.check(p&&button&&p.applied&&p.selectedEdge==="hover-enter"&&!h.item("creationStationFxStudioEntry").visible&&!h.item("creationStationEffectEvent_open").visible,"real Interaction owner; no false window timeline"))return;
                if(!h.check(h.click("interactionEdge-press")&&h.click("interactionDuration",.35)&&h.click("interactionEase-linear"),"actual edge duration and easing pointer"))return;h.step++;return;
            case 4:
                if(!h.check(p.recipe.edges.press.durationMs>500&&p.recipe.edges.press.easing==="linear"&&h.click("interactionState-press")&&h.click("interactionColor-yellow"),"independent press edge and state color"))return;h.step++;return;
            case 5:
                if(!h.check(p.recipe.states.press.color==="#FFFF00"&&p.recipe.edges["hover-enter"].durationMs===360&&h.click("interactionPreviewButton"),"actual preview button pointer"))return;
                h.savedRecipe=JSON.stringify(p.recipe);h.step++;return;
            case 6:
                if(!h.check(p.clicks===1&&h.click("creationStationEffectMode_glow"),"real click local receipt and leave category"))return;h.step++;return;
            case 7:
                if(!h.check(p&&!p.visible&&h.click("creationStationEffectMode_interaction"),"same hidden session across category"))return;h.step++;return;
            case 8:
                if(!h.check(p.visible&&JSON.stringify(p.recipe)===h.savedRecipe&&h.geo()===h.geometry&&h.pal()===h.palette,"retained recipe, no live writes"))return;
                surface.width=320;surface.height=280;h.step++;return;
            case 9:{
                const w=h.item("creationStationInteractionWorkspace"),v=h.item("creationStationInteractionVerticalScrollbar"),x=h.item("creationStationInteractionHorizontalScrollbar");
                if(!h.check(w.contentWidth>=510&&v.visible&&x.visible&&pointer.mouseClick(v,v.width/2,v.height-3,Qt.LeftButton,Qt.NoModifier,0)&&pointer.mouseClick(x,x.width-3,x.height/2,Qt.LeftButton,Qt.NoModifier,0),"real compact scroll rails"))return;h.step++;return;
            }
            case 10:
                if(!h.check(h.item("creationStationInteractionWorkspace").contentX>0&&h.item("creationStationInteractionWorkspace").contentY>0,"both rails advance"))return;
                console.info("INTERACTION_ROUTE_NATIVE_PASS category=1 state_edge=1 click=1 retention=1 compact=1");Qt.quit();return;
            }
        }
    }
}
