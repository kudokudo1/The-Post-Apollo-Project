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
 property string paletteBytes:""
 property string fixedInk:""
 property var original:null
 function find(o,n){if(!o)return null;if(o.objectName===n)return o;for(const child of o.children||[]){const r=find(child,n);if(r)return r;}return null;}
 function item(n){return find(s,n);}
 function check(ok,label){if(!ok){console.error("MATERIAL_TINT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(n,f=.5){
    const i=item(n);if(!i)return false;
    const scroll=item("creationStationTextureBuildScroll");
    if(n.indexOf("creationStationMaterialTint")===0&&scroll){
        const at=i.mapToItem(scroll.contentItem,0,0);
        if(at.y<scroll.contentY||at.y+i.height>scroll.contentY+scroll.height)scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,at.y-8));
    }
    return pointer.mouseClick(i,i.width*f,i.height/2,Qt.LeftButton,Qt.NoModifier,20);
 }
 function capture(n,name){const i=item(n);capturing=true;if(!check(i&&i.grabToImage(img=>{check(img.saveToFile(Quickshell.env("PA_TINT_OUT")+"/"+name+".png"),"save "+name);h.capturing=false;h.step++;}),"capture "+name))return;}
 Timer{repeat:true;running:true;interval:250
 onTriggered:{
  if(++h.ticks>140){h.check(false,"timeout "+h.step);return;}
  const d=s.textureDraftLoader.item,p=s.paletteDraftLoader.item,c=s.canvasDraftLoader.item;
  if(!d||!p||!c||h.capturing)return;
  switch(h.step){
  case 0:if(h.check(h.click("creationStationMode_textures"),"Magick pointer"))h.step++;return;
  case 1:if(h.check(h.click("creationStationMagickMode_textures")&&d.loadFactoryMaterial("aluminum",true),"actual aluminum source"))h.step++;return;
  case 2:
    if(!h.item("creationStationMaterialTint_dark"))return;
    h.paletteBytes=JSON.stringify(p.document);h.original=d.selectedResolvedLayer;
    if(!h.check(h.click("creationStationMaterialTint_dark"),"actual Dark swatch pointer"))return;h.step++;return;
  case 3:
    if(!h.check(d.selectedTint?.mode==="fixed"&&d.selectedTint.color===String(p.colorFor("dark")).toUpperCase()&&JSON.stringify(p.document)===h.paletteBytes,"fixed exact palette reference no mutation"))return;
    h.fixedInk=d.selectedTint.color;
    h.capture("creationStationTextureSpecimen","fixed-dark");return;
  case 4:
    if(!h.check(p.selectRole("dark")&&p.editHsv(.12,.7,.55)&&d.selectedTint.color===h.fixedInk,"fixed remains when real Palette changes"))return;
    if(!h.check(h.click("creationStationMaterialTintLinked"),"actual Linked pointer"))return;h.step++;return;
  case 5:
    if(!h.check(d.selectedTint.mode==="linked"&&d.selectedTint.color===String(p.colorFor("dark")).toUpperCase()&&d.selectedTint.color!==h.fixedInk,"linked actual palette follows"))return;
    if(!h.check(p.editHsv(.52,.72,.48),"second Palette edit"))return;
    h.paletteBytes=JSON.stringify(p.document);
    if(!h.check(h.click("creationStationMaterialTintSlider_brightness",.7)&&h.click("creationStationMaterialTintSlider_variation",.65),"actual derivation sliders"))return;h.step++;return;
  case 6:
    if(!h.check(d.selectedTint.brightness>0&&d.selectedTint.variation>0&&d.selectedTint.color===String(p.colorFor("dark")).toUpperCase()
      &&JSON.stringify(p.document)===h.paletteBytes&&d.density===h.original.density&&d.strength===h.original.strength&&d.mottle===h.original.mottle,
      "material derivation preserves exact palette bytes and brush geometry"))return;
    h.capture("creationStationTextureSpecimen","linked-derived");return;
  case 7:
    if(!h.check(c.applyTexture(d.recipe)&&c.addPositiveLayer("#ED981A")&&c.setPositiveTextureEnabled(true,d.recipe),"actual shared Form snapshots"))return;
    const raw=JSON.stringify(c.rawFormDocument);if(!h.check(p.editHsv(.31,.8,.75),"later palette edit"))return;
    if(!h.check(JSON.stringify(c.rawFormDocument)===raw&&c.currentFormDocument.assembly.shapes[0].appliedTexture.layers[0].paletteTint.color===String(p.colorFor("dark")).toUpperCase(),"Form raw untouched, linked resolved fallback follows"))return;
    if(!h.check(h.click("creationStationMode_surface"),"actual Canvas route"))return;
    h.step++;return;
  case 8:
    if(!h.item("creationStationCanvasSpecimen"))return;
    h.capture("creationStationCanvasSpecimen","linked-form");return;
  case 9:
    if(!h.check(h.click("creationStationMode_textures")&&d.loadFactoryMaterial("post-apollo-black-plastic",true),"actual plastic source"))return;
    h.step++;return;
  case 10:
    if(!h.item("creationStationMaterialTint_dark"))return;
    if(!h.check(h.click("creationStationMaterialTint_dark")&&d.setTintParameter("variation",10),"actual plastic pigment"))return;
    h.step++;return;
  case 11:
    if(!h.check(h.item("creationStationPlasticSource_layer-1")&&h.item("creationStationPlasticSourceGrain_layer-1"),"actual source plastic and shared grain retained"))return;
    h.capture("creationStationTextureSpecimen","plastic-tint");return;
  case 12:
    d.reliefEnabled=true;h.step++;return;
  case 13:
    const relief=h.item("creationStationMaterialRelief");
    if(!relief||!relief.scene)return;
    if(!h.check(relief.parameters.paletteTint.color===d.selectedTint.color&&relief.scene.elements.length>10,"actual material relief retains same tint and geometry"))return;
    h.capture("creationStationMaterialRelief","plastic-relief");return;
  case 14:
    console.info("MATERIAL_TINT_NATIVE_PASS fixed=1 linked=1 brightness=1 gradient=1 untouched_palette=1 embedded_form=1 plastic=1 relief=1");
    Qt.quit();return;
  }
 }
 }
}
