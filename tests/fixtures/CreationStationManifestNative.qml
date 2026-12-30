import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 TestEvent{id:pointer}
 Window{visible:true;width:1480;height:960;CreationStationSurface{id:s;x:20;y:40;width:1380;height:830;menuOpen:true}}
 property int step:0
 property int ticks:0
 property bool capturing:false
 property string original:""
 function find(o,n){if(!o)return null;if(o.objectName===n)return o;for(const ch of o.children||[]){const r=find(ch,n);if(r)return r;}return null;}
 function item(n){return find(s,n);}
 function check(ok,label){if(!ok){console.error("MANIFEST_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(n,f=.5){const i=item(n);return !!i&&pointer.mouseClick(i,i.width*f,i.height/2,Qt.LeftButton,Qt.NoModifier,20);}
 function capture(name){const i=item("creationStationEffectsStage");capturing=true;if(!check(i&&i.grabToImage(img=>{check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"save "+name);h.capturing=false;h.step++;}),"capture "+name))return;}
 Timer{repeat:true;running:true;interval:250
 onTriggered:{
  if(++h.ticks>180){h.check(false,"timeout "+h.step);return;}
  const a=s.animationDraftLoader.item,d=s.effectsDraftLoader.item;
  if(h.capturing)return;
  switch(h.step){
  case 0:if(h.check(h.click("creationStationMode_textures"),"Magick pointer"))h.step++;return;
  case 1:if(h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))h.step++;return;
  case 2:if(h.check(h.click("creationStationEffectMode_animation"),"actual Animation category"))h.step++;return;
  case 3:
    const list=h.item("creationStationFxCatalogList");if(!list)return;
    list.positionViewAtIndex(list.count-1,ListView.Contain);h.step++;return;
  case 4:if(h.check(h.click("creationStationFxSource_manifest-fx"),"actual full Manifest catalog pointer"))h.step++;return;
  case 5:
    if(!d||!a||!h.item("creationStationEffectsActor"))return;
    if(!h.check(d.recipe.version===3&&d.synchronizedClock&&a.recipe.durationMs===1800&&d.currentDocument.recipe.motion.recipe.durationMs===1800&&!d.soundArmed,"one real shared clock and durable embedded edited motion"))return;
    if(!h.check(d.scrub(500),"actual shared scrub 500"))return;h.step++;return;
  case 6:
    const warp=h.item("creationStationEffectsDistortion");if(!warp||!warp.ready)return;
    if(!h.check(d.sample.glow>0&&d.distortionActive&&warp.active&&a.sample.opacity>0&&a.sample.opacity<1000&&d.sample.flash===0&&h.item("creationStationEffectsActor").scale<1.1,"glow + real pixel warp during appear"))return;
    h.capture("manifest-warp");return;
  case 7:if(h.check(d.scrub(1180),"actual shared flash/glitter/light stage"))h.step++;return;
  case 8:
    const light=h.item("creationStationEffectsLightSpecimen");if(!light||!light.scene||light.rebuilding)return;
    if(!h.check(!d.distortionActive&&d.sample.flash>0&&d.sample.glitter>0&&light.lightSource.intensity>0&&!d.soundArmed&&!d.cuePlayed,"actual point light and real flash/glitter, scrub silent"))return;
    h.capture("manifest-light");return;
  case 9:if(h.check(d.scrub(1640),"actual shared wear stage"))h.step++;return;
  case 10:
    if(!h.check(d.wearVisible&&d.wearStep===1&&h.item("creationStationEffectsWearSpecimen")&&d.lightSource===null,"actual exposure wear after light"))return;
    h.capture("manifest-wear");return;
  case 11:if(h.check(d.scrub(1800),"settle"))h.step++;return;
  case 12:
    if(!h.check(!d.distortionActive&&!d.wearVisible&&d.lightSource===null&&d.sample.glow===0&&d.sample.flash===0&&d.sample.glitter===0&&a.sample.scale===1000&&a.sample.opacity===1000,"all transients settle and motion stable"))return;
    h.capture("manifest-settled");return;
  case 13:
    h.original=JSON.stringify(d.currentDocument);
    if(!h.check(!d.edit("light","startMs",500)&&JSON.stringify(d.currentDocument)===h.original,"incompatible same-face overlap refused"))return;
    if(!h.check(h.click("creationStationEffectsLayer_glow"),"real layer pointer"))return;
    h.step++;return;
  case 14:
    if(!h.check(d.edit("glow","opacity",650)&&d.currentDocument.recipe.motion.recipe.durationMs===1800&&d.dirty,"independent effect edit preserves embedded motion"))return;
    if(!h.check(h.click("creationStationEffectsLayer_sound")&&h.click("creationStationEffectsSoundArm")&&d.scrub(900)&&d.play(),"explicit actual sound arm/play"))return;h.step++;return;
  case 15:
    if(!d.cuePlayed)return;
    const audition=h.item("creationStationFxSoundAudition");
    if(!h.check(audition&&audition.requestId.length>0,"real existing H7 cue owner request"))return;
    d.pause();d.retire();
    if(!h.check(d.scrub(1020)&&d.play(),"play through actual point-light window"))return;
    h.step++;return;
  case 16:
    if(d.previewTime<1180)return;
    const liveLight=h.item("creationStationEffectsLightSpecimen");
    if(!h.check(liveLight&&liveLight.frameCount>1&&liveLight.scene&&d.previewTime<1530,"actual moving illumination renders while clock runs"))return;
    d.pause();
    console.info("MANIFEST_NATIVE_PASS shared_clock=1 actor=1 actual_warp=1 glow=1 flash=1 glitter=1 point_light=1 cue_silent=1 explicit_sound=1 playing_light=1 wear=1 settle=1 overlap_refusal=1 motion_snapshot=1");Qt.quit();return;
  }
 }
 }
}
