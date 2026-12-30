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
    function check(ok,label){if(!ok){console.error("ANIMATION_STUDIO_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(name,fraction=.5){
        const v=item(name);return !!v&&pointer.mouseClick(v,v.width*fraction,v.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    property bool reopen:Quickshell.env("PA_ANIM_MODE")==="reopen"
    Timer {
        repeat:true;running:true;interval:180
        onTriggered:{
            if(++h.ticks>140){h.check(false,"archive timeout "+h.step);return;}
            if(!creation.geometryRecovered||!creation.screen)return;
            if(!h.shown){creation.menuOpen=true;creation.requestSizeTick(100);h.shown=true;return;}
            if(!surface)return;
            const d=surface.animationDraftLoader.item, owner=surface.archiveOwner;
            const assets=owner?.snapshot?.assets?.["authoring-animation"]??[];
            switch(h.step){
            case 0:if(!h.check(h.click("creationStationMode_textures"),"Magick pointer"))return;h.step++;return;
            case 1:if(!h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))return;h.step++;return;
            case 2:
                if(!owner?.snapshot||owner.busy)return;
                if(h.reopen&&assets.length!==1){h.check(false,"durable catalog row absent");return;}
                if(!h.check(h.click(h.reopen?"creationStationFxSource_animation-asset:"+assets[0].id:"creationStationFxSource_studio"),"catalog pointer"))return;
                h.step++;return;
            case 3:
                if(!d)return;
                if(h.reopen){
                    if(owner.busy)return;
                    if(!h.check(d.sourceRef?.id===assets[0].id&&d.recipe.durationMs===3200&&d.recipe.tracks.scale[0].value===100&&d.recipe.tracks.opacity[0].value===0,"single catalog row loads exact animation"))return;
                }else{
                    if(!h.check(d.loadStarter("appear")&&d.setDuration(3200)&&d.selectTrack("rotation")&&d.scrub(530)&&d.addKey()&&d.setKeyValue(118)&&d.setEasing("hold"),"author exact recipe"))return;
                    const name=h.item("creationStationAnimationName");
                    if(!h.check(name&&h.click("creationStationAnimationName"),"name input pointer"))return;
                    name.text="Orbit Widget";name.textEdited();
                    if(!h.check(d.displayName==="Orbit Widget"&&h.click("creationStationAnimationSave"),"named Save pointer"))return;
                }
                h.step++;return;
            case 4:
                if(owner.busy||!d?.sourceRef)return;
                if(!h.check(assets.length===1&&assets[0].name==="Orbit Widget"&&d.sourceName==="Orbit Widget"&&!d.dirty&&d.recipe.durationMs===3200&&d.recipe.tracks.rotation.some(k=>k.time===530&&k.value===118&&k.easing==="hold"),"exact durable recipe and receipt"))return;
                if(!h.check(d.scrub(530)&&Math.abs(h.item("creationStationAnimationActor").rotation-118)<.01,"actual loaded actor transform"))return;
                console.info("ANIMATION_ARCHIVE_NATIVE_PASS",h.reopen?"REOPEN":"SAVE",d.sourceRef.sha256);
                Qt.quit();return;
            }
        }
    }
}
