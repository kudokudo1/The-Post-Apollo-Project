import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial
ShellRoot{
 id:h
 readonly property bool reopen:Quickshell.env("PA_MANIFEST_MODE")==="reopen"
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 Spatial.SpatialWidgetRegistry{id:registry}
 Spatial.SpatialRequestRouter{id:router;registry:registry}
 CreationStationW {
    id:creation;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router
    Spatial.SpatialWidgetRegistration{registry:registry;owner:creation;widgetId:"creation-station";displayName:"CREATION STATION"}
 }
 readonly property var s:find(creation.contentItem,"creationStationWidgetFrame")
 property bool shown:false
 property int step:0
 property int ticks:0
 property bool capturing:false
 function find(o,n){if(!o)return null;if(o.objectName===n)return o;for(const ch of o.children||[]){const r=find(ch,n);if(r)return r;}return null;}
 function item(n){return find(s,n);}
 function check(ok,label){if(!ok){console.error("MANIFEST_ARCHIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(n){const i=item(n);return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,20);}
 Timer{repeat:true;running:true;interval:240
 onTriggered:{
  if(++h.ticks>170){h.check(false,"timeout "+h.step);return;}
  if(!creation.geometryRecovered||!creation.screen||h.capturing)return;
  if(!h.shown){creation.menuOpen=true;creation.requestSizeTick(100);h.shown=true;return;}
  if(!h.s)return;
  const a=h.s.animationDraftLoader.item,d=h.s.effectsDraftLoader.item,owner=h.s.archiveOwner,assets=owner?.snapshot?.assets?.["authoring-effects"]??[];
  switch(h.step){
  case 0:if(h.check(h.click("creationStationMode_textures"),"Magick pointer"))h.step++;return;
  case 1:if(h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))h.step++;return;
  case 2:if(h.check(h.click("creationStationEffectMode_distortion"),"Distortion direct shared studio"))h.step++;return;
  case 3:
    if(!owner?.snapshot||owner.busy)return;
    const list=h.item("creationStationFxCatalogList");if(!list)return;
    if(h.reopen){
        if(!h.check(assets.length===1,"actual durable catalog"))return;
        const pane=h.item("creationStationMagickEffectsSections"),idx=pane.sources.findIndex(r=>r.id==="effects-asset:"+assets[0].id);
        if(!h.check(idx>=0,"exact composition list row"))return;
        list.positionViewAtIndex(idx,ListView.Contain);
    }else list.positionViewAtIndex(list.count-1,ListView.Contain);
    h.step++;return;
  case 4:
    if(h.check(h.click(h.reopen?"creationStationFxSource_effects-asset:"+assets[0].id:"creationStationFxSource_manifest-fx"),"actual composition catalog pointer"))h.step++;return;
  case 5:
    if(!a||!d)return;
    if(h.reopen){
        if(owner.busy||!d.sourceRef)return;
        if(!h.check(d.selectedEffect==="distortion"&&d.synchronizedClock&&a.recipe.durationMs===1900&&d.recipe.motion.recipe.durationMs===1900&&d.recipe.distortion.kind==="manifest"&&d.recipe.light.kind==="point"&&!d.dirty&&!d.soundArmed,"cold linked motion + exact stage layers"))return;
        h.step=7;return;
    }
    if(!h.check(d.selectedEffect==="distortion"&&d.recipe.version===3&&d.synchronizedClock&&a.setDuration(1900)&&d.currentDocument.recipe.motion.recipe.durationMs===1900,"edited existing motion captured by composition"))return;
    const name=h.item("creationStationEffectsName");
    if(!h.check(name&&h.click("creationStationEffectsName"),"actual name input"))return;
    name.text="Manifest Study";name.textEdited();
    if(h.check(h.click("creationStationEffectsSave"),"actual named Save"))h.step++;return;
  case 6:
    if(owner.busy||!d.sourceRef)return;
    if(!h.check(assets.length===1&&d.sourceName==="Manifest Study"&&!d.dirty&&d.recipe.motion.recipe.durationMs===1900,"exact durable receipt and embedded motion"))return;
    h.step++;return;
  case 7:
    if(h.check(d.scrub(500),"shared clock preview"))h.step++;return;
  case 8:
    const warp=h.item("creationStationEffectsDistortion");
    if(!warp?.ready)return;
    const stage=h.item("creationStationEffectsStage");h.capturing=true;
    if(!h.check(stage.grabToImage(img=>{
        h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+(h.reopen?"reopened":"saved")+"-manifest.png"),"actual raster");
        h.capturing=false;h.step++;
    }),"capture request"))return;
    return;
  case 9:
    console.info("MANIFEST_ARCHIVE_NATIVE_PASS",h.reopen?"REOPEN":"SAVE",d.sourceRef.sha256);Qt.quit();return;
  }
 }
 }
}
