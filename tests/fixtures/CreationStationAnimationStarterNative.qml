import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/CreationStationAnimationRecipe.js" as Recipe
ShellRoot{
 id:h
 TestEvent{id:pointer}
 Window{visible:true;width:1480;height:960;CreationStationSurface{id:s;x:20;y:40;width:1380;height:830;menuOpen:true}}
 property int step:0
 property int ticks:0
 property bool capturing:false
 property var before:null
 function find(o,n){if(!o)return null;if(o.objectName===n)return o;for(const ch of o.children||[]){const r=find(ch,n);if(r)return r;}return null;}
 function item(n){return find(s,n);}
 function check(ok,label){if(!ok){console.error("STARTER_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(n){const i=item(n);return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,20);}
 function reveal(idx){const v=item("creationStationFxCatalogList");if(!v)return false;v.positionViewAtIndex(idx,ListView.Contain);return true;}
 function capture(name){const i=item("creationStationAnimationStage");capturing=true;if(!check(i&&i.grabToImage(img=>{check(img.saveToFile(Quickshell.env("PA_STARTER_OUT")+"/"+name+".png"),"save "+name);h.capturing=false;h.step++;}),"capture "+name))return;}
 Timer{repeat:true;running:true;interval:230
 onTriggered:{
  if(++h.ticks>120){h.check(false,"timeout "+h.step);return;}
  const d=s.animationDraftLoader.item;
  if(h.capturing)return;
  switch(h.step){
  case 0:
    if(!h.check(Recipe.beginnerPresets.every(p=>Recipe.valid(Recipe.starter(p.id))),"all actual starter tracks valid"))return;
    if(h.check(h.click("creationStationMode_textures"),"Magick pointer"))h.step++;return;
  case 1:if(h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))h.step++;return;
  case 2:if(h.check(h.click("creationStationEffectMode_animation"),"Animation actual category"))h.step++;return;
  case 3:if(h.check(h.reveal(1)&&h.click("creationStationFxSource_starter:slide"),"actual Slide catalog pointer"))h.step++;return;
  case 4:
    if(!d||!h.item("creationStationAnimationActor"))return;
    if(!h.check(d.recipe.tracks.x[0].value===-1000&&d.recipe.tracks.x[1].value===0&&!d.dirty,"actual editable Slide in Studio"))return;
    const left=h.item("creationStationStarterPrevious"),right=h.item("creationStationStarterNext"),studio=h.item("creationStationAnimationStudio");
    if(!h.check(left&&right&&studio&&left.direction==="left"&&right.direction==="right"&&left.label==="⮜"&&right.label==="⮞","canonical actual starter arrows"))return;
    const index=studio.starterIndex;
    if(!h.check(h.click("creationStationStarterNext")&&studio.starterIndex===(index+1)%Recipe.beginnerPresets.length&&h.click("creationStationStarterPrevious")&&studio.starterIndex===index,"real starter arrow pointer roundtrip"))return;
    h.before=h.item("creationStationAnimationActor").x;
    if(!h.check(d.scrub(500),"same transport scrub"))return;h.step++;return;
  case 5:
    if(!h.check(h.item("creationStationAnimationActor").x>h.before&&h.reveal(7),"slide actor real position"))return;h.step++;return;
  case 6:if(h.check(h.click("creationStationFxSource_starter:appear"),"actual Appear catalog pointer"))h.step++;return;
  case 7:
    if(!h.check(d.sample.opacity===0&&d.sample.scale===100&&!d.dirty,"actual near-zero appearance"))return;
    h.capture("appear-start");return;
  case 8:
    if(!h.check(d.scrub(500),"shared scrub"))return;h.step++;return;
  case 9:
    if(!h.check(d.sample.opacity>0&&d.sample.opacity<1000&&d.sample.scale>100&&d.sample.scale<1000,"editable appearance ramps"))return;
    h.capture("appear-mid");return;
  case 10:
    if(!h.check(d.scrub(1000),"end scrub"))return;h.step++;return;
  case 11:
    if(!h.check(d.sample.opacity===1000&&d.sample.scale===1000,"appearance settles"))return;
    h.capture("appear-end");return;
  case 12:
    h.before=JSON.stringify(d.recipe.tracks.scale);
    if(!h.check(h.click("creationStationStarterOverlay"),"actual stage overlay pointer"))return;
    h.step++;return;
  case 13:
    if(!h.check(d.recipe.tracks.x[0].value===-1000&&JSON.stringify(d.recipe.tracks.scale)===h.before&&d.dirty,"overlay independent motion track"))return;
    h.before=JSON.stringify(d.recipe);
    if(!h.check(h.click("creationStationStarterOverlay"),"collision pointer"))return;h.step++;return;
  case 14:
    if(!h.check(JSON.stringify(d.recipe)===h.before&&d.notice.includes("COLLISION"),"collision refused without silent overwrite"))return;
    if(!h.check(h.click("creationStationStarterNext")&&h.click("creationStationStarterAppend"),"actual append Drop pointer"))return;
    h.step++;return;
  case 15:
    if(!h.check(d.recipe.durationMs===1800&&d.recipe.tracks.y.some(k=>k.time>0&&k.value===-1000)&&Recipe.valid(d.recipe),"append timed sequence"))return;
    h.before=JSON.stringify(d.recipe);
    if(!h.check(h.reveal(1),"reveal original starter"))return;h.step++;return;
  case 16:
    if(h.check(h.click("creationStationFxSource_starter:slide"),"dirty catalog pointer"))h.step++;return;
  case 17:
    if(!h.check(JSON.stringify(d.recipe)===h.before&&d.notice.includes("REFUSED")&&h.item("creationStationAnimationStudio"),"dirty selection guard retains Studio"))return;
    console.info("STARTER_NATIVE_PASS all=10 direct=1 appear=1 overlay=1 collision=1 append=1 dirty=1");Qt.quit();return;
  }
 }
 }
}
