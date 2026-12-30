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
 property var geometry:null
 property string pigment:""
 property string paletteBytes:""
 function find(o,n){if(!o)return null;if(o.objectName===n)return o;for(const ch of o.children||[]){const r=find(ch,n);if(r)return r;}return null;}
 function item(n){return find(s,n);}
 function check(ok,label){if(!ok){console.error("LIGHT_NATIVE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(n,f=.5){const i=item(n);return !!i&&pointer.mouseClick(i,i.width*f,i.height/2,Qt.LeftButton,Qt.NoModifier,20);}
 function capture(name){const i=item("creationStationLightSpecimen");capturing=true;if(!check(i&&i.grabToImage(img=>{check(img.saveToFile(Quickshell.env("PA_LIGHT_OUT")+"/"+name+".png"),"save "+name);h.capturing=false;h.step++;}),"capture "+name))return;}
 function geometryOf(scene){return JSON.stringify(scene.elements.map(e=>e.vertices));}
 Timer{repeat:true;running:true;interval:240
 onTriggered:{
  if(++h.ticks>120){h.check(false,"timeout "+h.step);return;}
  const material=s.textureDraftLoader.item,c=s.canvasDraftLoader.item,p=s.paletteDraftLoader.item,l=s.lightDraftLoader.item,R=h.item("creationStationLightSpecimen");
  if(!material||!c||!p||h.capturing)return;
  switch(h.step){
  case 0:if(h.check(h.click("creationStationMode_textures"),"Magick pointer"))h.step++;return;
  case 1:if(h.check(h.click("creationStationMagickMode_effects"),"FX pointer"))h.step++;return;
  case 2:if(h.check(h.click("creationStationEffectMode_light"),"Light actual category pointer"))h.step++;return;
  case 3:
    if(!l||!R||R.rebuilding)return;
    h.pigment=JSON.stringify(material.recipe);h.paletteBytes=JSON.stringify(p.document);
    if(h.check(h.click("creationStationLightSpecimen_alloy"),"actual PX alloy source"))h.step++;return;
  case 4:
    if(!R||R.rebuilding||!R.scene)return;
    h.geometry=h.geometryOf(R.scene);h.capture("directional");return;
  case 5:
    if(!h.check(h.click("creationStationLightKind_point")&&h.click("creationStationLightColor_cyan"),"actual point and color pointers"))return;
    h.step++;return;
  case 6:
    if(!R||R.rebuilding||!R.scene)return;
    if(!h.check(h.geometry===h.geometryOf(R.scene)&&l.recipe.kind==="point"&&l.recipe.color===String(p.colorFor("cyan")).toUpperCase(),"actual mesh geometry unchanged and typed colored point"))return;
    h.capture("point");return;
  case 7:
    if(!h.check(h.click("creationStationLightSlider_distance",.8)&&h.click("creationStationLightSlider_intensity",.8),"real distance and intensity sliders"))return;
    h.step++;return;
  case 8:
    if(!R||R.rebuilding||!R.scene)return;
    if(!h.check(h.geometry===h.geometryOf(R.scene)&&l.recipe.distance>140&&l.recipe.intensity>100&&JSON.stringify(material.recipe)===h.pigment&&JSON.stringify(p.document)===h.paletteBytes,"lighting non-destructive actual model"))return;
    h.capture("point-far");return;
  case 9:
    if(!h.check(c.chooseCorners("ellipse")&&c.addNegativeHole()&&c.setNegativeParameter("rotation",25)&&h.click("creationStationLightTarget_form"),"actual Canvas shaped cutout"))return;
    h.step++;return;
  case 10:
    if(!R||R.rebuilding||!R.scene)return;
    if(!h.check(R.target==="form"&&R.domains.length===1&&R.domains[0].holes.length===1&&R.scene.elements.length>10,"actual geometrically cut mesh light source"))return;
    h.capture("shape");return;
  case 11:
    if(!h.check(h.click("creationStationLightReset"),"actual source reset"))return;
    h.step++;return;
  case 12:
    if(!h.check(l.recipe.kind==="directional"&&l.recipe.color==="#FFFFFF"&&l.recipe.intensity===100,"actual light reset"))return;
    console.info("LIGHT_NATIVE_PASS geometry=1 directional=1 point=1 color=1 distance=1 intensity=1 material_untouched=1 palette_untouched=1 cutout=1 reset=1");Qt.quit();return;
  }
 }
 }
}
