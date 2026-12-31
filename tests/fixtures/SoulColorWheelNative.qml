import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
import "components"

ShellRoot {
 id:h
 property int step:0
 property int ticks:0
 property int index:0
 property bool waiting:false
 property var shapes:["star","square","triangle","circle"]
 property string sourceState:""
 property string localState:""
 property var stripBefore:null
 TestEvent{id:pointer}
 PanelWindow {
   screen:Quickshell.screens[0];anchors{bottom:true;right:true}
   implicitWidth:70;implicitHeight:70;color:"transparent"
   SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name);}
 function require(ok,label){if(!ok){console.error("SOUL_COLOR_WHEEL_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){return item&&item.visible&&pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 function source(){const a=window.artboardDraft;return JSON.stringify([String(Colors.red),String(Colors.white),a.boards,a.selectedId]);}
 function ink(){const d=window.layoutDraft.colorDraft;return JSON.stringify([d.pickerShape,d.hue,d.saturation,d.brightness,d.selectedHex]);}
 Timer {
   interval:250;repeat:true;running:true
   onTriggered:{
     if(++h.ticks>150){h.require(false,"timeout "+h.step);return;}
     if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
     if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
     const d=window.layoutDraft,c=d.colorDraft,p=h.get("soulPane3ColorWheel"),wheel=h.get("soulPane3HsvWheel"),rail=h.get("soulPane3PickerShapeRail");
     if(h.step===1){
       const f=h.get("soulPane3InkFooter"),r=h.get("soulPane3InkReadout");if(!h.require(f&&r&&Math.abs(r.y+r.height-f.height)<.1,"existing channel fields flush to footer bottom"))return;
       if(!h.require(p&&wheel&&rail&&rail.visible&&rail.columns===4&&c.pickerShape==="star"&&c.selectedHex==="#FFFFFF","actual initial compact wheel and curved star"))return;
       h.sourceState=h.source();d.setExtent("left-inner",170);d.setPaneExtent(3,260);h.step++;return;
     }
     if(h.step===2){
       const buttons=h.shapes.map(name=>h.get("soulPane3PickerShape_"+name));
       if(!h.require(rail.columns===4&&buttons.every((b,i)=>b&&Math.abs(b.x-i*(b.width+rail.spacing))<.1)&&h.click(buttons[h.index]),"actual ordered wide shape selector "+h.shapes[h.index]))return;
       h.step++;return;
     }
     if(h.step===3){
       if(!h.require(c.pickerShape===h.shapes[h.index]&&h.get("soulPane3PickerShape_"+h.shapes[h.index]).selected,"actual shape state"))return;
       const r=wheel.ringMarkerRadius,hue=h.index/4,angle=hue*Math.PI*2;
       if(!h.require(h.click(wheel,wheel.centerX+r*Math.cos(angle),wheel.centerY+r*Math.sin(angle)),"actual hue ring pointer"))return;
       h.step++;return;
     }
     if(h.step===4){
       const hue=h.index/4,dist=Math.abs(c.hue-hue);
       if(!h.require(Math.min(dist,1-dist)<.02,"actual hue ring value "+c.hue))return;
       if(!h.require(h.click(wheel,wheel.centerX+wheel.fieldRadius*.15,wheel.centerY-wheel.fieldRadius*.15),"actual SV pointer"))return;
       h.step++;return;
     }
     if(h.step===5){
       if(!h.require(c.saturation>0&&c.saturation<1&&c.brightness>0&&c.brightness<1&&h.get("soulPane3SelectedHex").text===c.selectedHex&&h.source()===h.sourceState,"actual bounded SV, exact readout and no global/board mutation"))return;
       h.capture(p,"soul-color-"+h.shapes[h.index]);return;
     }
     if(h.step===6){
       h.index++;if(h.index<h.shapes.length){h.step=2;return;}
       h.localState=h.ink();const strip=h.get("soulPane3ControlStrip"),pt=strip.mapToItem(window.contentItem,0,0);h.stripBefore=[pt.x,pt.y,strip.width,strip.height];if(h.click(h.get("soulPane3Mode_2")))h.step++;return;
     }
     if(h.step===7){const strip=h.get("soulPane3ControlStrip"),pt=strip.mapToItem(window.contentItem,0,0),hue=h.get("soulPane3Slider_h");if(!h.require(!p&&h.ink()===h.localState&&JSON.stringify([pt.x,pt.y,strip.width,strip.height])===JSON.stringify(h.stripBefore)&&hue.horizontalLayout,"mode leaves color owner and identical horizontal bottom strip"))return;if(h.click(h.get("soulPane3Mode_1")))h.step++;return;}
     if(h.step===8){if(!h.require(p&&h.ink()===h.localState,"same local color restores"))return;d.setExtent("left-inner",48);d.setPaneExtent(3,170);h.step++;return;}
     if(h.step===9){const f=h.get("soulPane3InkFooter"),r=h.get("soulPane3InkReadout");if(!h.require(f&&r&&Math.abs(r.y+r.height-f.height)<.1&&wheel.width>=10,"compact actual picker retains area above bottom readout"))return;if(!h.require(rail.columns===4&&rail.visible&&h.ink()===h.localState&&d.movePane(3,"right-inner",0),"compact color and actual relocation"))return;h.step++;return;}
     if(h.step===10){if(!h.require(p&&h.ink()===h.localState&&h.source()===h.sourceState&&d.paneLocation(3)==="right-inner","relocation retains independent color and owner"))return;
       h.capture(h.get("soulNumberedPane_3"),"soul-color-bottom-footer");return;}
     if(h.step===11){console.info("SOUL_COLOR_WHEEL_NATIVE_PASS actual_hsv=1 shapes=4 ring=4 sv=4 compact=1 native_mode=1 relocation=1 isolated=1");Qt.quit();}
   }
 }
}
