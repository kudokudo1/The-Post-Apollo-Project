import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial

ShellRoot {
    id:h
    TestEvent {id:pointer}
    Spatial.WidgetGeometryStore {id:store}
    Spatial.SpatialWidgetRegistry {id:registry}
    Spatial.SpatialRequestRouter {id:router;registry:registry}
    CreationStationW {
        id:creation;screen:Quickshell.screens[0]
        geometryStore:store;spatialRouter:router
        Spatial.SpatialWidgetRegistration {registry:registry;owner:creation;widgetId:"creation-station";displayName:"CREATION STATION"}
    }
    readonly property var surface:find(creation.contentItem,"creationStationWidgetFrame")
    property bool shown:false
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
    function check(ok,label){if(!ok){console.error("EFFECTS_ARCHIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,fraction=.5){
        const v=item(name);return !!v&&pointer.mouseClick(v,v.width*fraction,v.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    property bool reopen:Quickshell.env("PA_EFFECTS_MODE")==="reopen"
    Timer {
        repeat:true;running:true;interval:180
        onTriggered:{
            if(++h.ticks>140){h.check(false,"archive timeout "+h.step);return;}
            if(!creation.geometryRecovered||!creation.screen)return;
            if(!h.shown){creation.menuOpen=true;creation.requestSizeTick(100);h.shown=true;return;}
            if(!surface)return;
            const d=surface.effectsDraftLoader.item, owner=surface.archiveOwner;
            const assets=owner?.snapshot?.assets?.["authoring-effects"]??[];
            switch(h.step){
            case 0:if(!h.check(h.click("creationStationMode_textures"),"Magick pointer"))return;h.step++;return;
            case 1:if(!h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))return;h.step++;return;
            case 2:if(!h.check(h.click("creationStationEffectMode_glitter"),"Glitter pointer"))return;h.step++;return;
            case 3:
                if(!owner?.snapshot||owner.busy)return;
                if(h.reopen&&assets.length!==1){h.check(false,"durable catalog row absent");return;}
                if(!h.check(h.click(h.reopen?"creationStationFxSource_effects-asset:"+assets[0].id:"creationStationFxSource_effects-studio"),"catalog pointer"))return;
                h.step++;return;
            case 4:
                if(!d)return;
                if(h.reopen){
                    if(owner.busy||!d.sourceRef)return;
                    if(!h.check(d.sourceRef&&d.recipe.glow.opacity===725,"direct clean load"))return;
                }else{
                    if(!h.check(d.edit("glow","opacity",725)&&d.edit("flash","enabled",true)&&d.edit("glitter","enabled",true)&&d.edit("sound","enabled",true)&&d.edit("sound","tone","press")&&d.edit("wear","enabled",true)&&d.edit("wear","material","fur"),"author exact recipe"))return;
                    const name=h.item("creationStationEffectsName");
                    if(!h.check(name&&h.click("creationStationEffectsName"),"name input pointer"))return;
                    name.text="Aurora Effect";name.textEdited();
                    if(!h.check(d.displayName==="Aurora Effect"&&h.click("creationStationEffectsSave"),"named Save pointer"))return;
                }
                h.step++;return;
            case 5:
                if(owner.busy||!d?.sourceRef)return;
                if(!h.check(assets.length===1&&assets[0].name==="Aurora Effect"&&d.sourceName==="Aurora Effect"&&!d.dirty&&d.recipe.glow.opacity===725&&d.recipe.glitter.enabled&&d.recipe.flash.enabled&&d.recipe.sound.tone==="press"&&d.recipe.wear.material==="fur"&&!d.soundArmed&&!d.linked,"exact durable recipe and receipt"))return;
                if(!h.check(d.scrub(150)&&h.item("creationStationEffectsActor").closeGlowOpacity===.725&&h.item("creationStationEffectsFlash").opacity>0,"actual loaded actor transform"))return;
                console.info("EFFECTS_ARCHIVE_NATIVE_PASS",h.reopen?"REOPEN":"SAVE",d.sourceRef.sha256);
                Qt.quit();return;
            }
        }
    }
}
