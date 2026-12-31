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
       h.sourceState=h.source();
       const compact=h.get("soulPane3CompactViewport");
       if(compact.contentHeight>compact.height){const bar=h.get("soulPane3CompactScrollbar");if(!h.require(bar?.visible&&pointer.mouseWheel(compact,compact.width/2,compact.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0),"actual short P3 overflow scroll"))return;h.step=110;return;}
       d.setExtent("left-inner",170);d.setPaneExtent(3,260);h.step++;return;
     }
     if(h.step===110){const compact=h.get("soulPane3CompactViewport");if(!h.require(compact.contentY>0,"short pane actually scrolls rather than clipping controls"))return;const shapes=h.get("soulPane3ShapeViewport");
       if(shapes?.horizontalOverflow){const b=h.get("soulPane3PickerShape_square"),before=shapes.contentX;if(!h.require(pointer.mouseWheel(b,b.width/2,b.height/2,Qt.NoButton,Qt.NoModifier,-120,0,0)&&shapes.contentX>before,"actual horizontal shape wheel remains independent during vertical overflow"))return;}
       d.setExtent("left-inner",170);d.setPaneExtent(3,260);h.step=2;return;}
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
     if(h.step===7){const strip=h.get("soulPane3ControlStrip"),pt=strip.mapToItem(window.contentItem,0,0),hue=h.get("soulPane3Slider_h");if(!h.require(!p&&h.ink()===h.localState&&JSON.stringify([pt.x,pt.y,strip.width,strip.height])===JSON.stringify(h.stripBefore)&&hue.horizontalLayout&&hue.width===strip.width&&!rail,"mode leaves color owner and identical horizontal bottom strip with Slider-only Hue"))return;if(h.click(h.get("soulPane3Mode_1")))h.step++;return;}
     if(h.step===8){if(!h.require(p&&h.ink()===h.localState,"same local color restores"))return;d.setExtent("left-inner",48);d.setPaneExtent(3,170);h.step++;return;}
     if(h.step===9){
       const front=h.get("soulPaneThreeSquareButton_1"),sub=h.get("soulPaneThreeSquareButton_2"),clear=h.get("soulPaneThreeTransparentInk");
       const compact=h.get("soulPane3CompactViewport"),loc=sub?.mapToItem(compact,0,0);
       if(sub&&compact.contentHeight>compact.height&&loc.y+sub.height>compact.height+.1){
           if(!h.require(pointer.mouseWheel(compact,compact.width/2,Math.min(3,compact.height/2),Qt.NoButton,Qt.NoModifier,0,-120,0),"actual compact overflow toward ink controls"))return;
           return;
       }
       const saved=c.slotHex("primary");
       if(!h.require(front?.visible&&sub?.visible&&clear?.visible&&h.click(sub,sub.width-1,sub.height-1)&&c.frontSlot==="secondary"&&c.selectedHex===c.slotHex("secondary"),"actual compact sub ink"))return;
       if(!h.require(h.click(clear)&&c.selectedAlpha===0&&c.frontSlot==="secondary"&&h.click(front,1,1)&&c.activeSlot==="primary"&&c.selectedHex===saved,"compact transparent and primary restore exact retained values"))return;
const f=h.get("soulPane3InkFooter"),r=h.get("soulPane3InkReadout");if(!h.require(f&&r&&Math.abs(r.y+r.height-f.height)<.1&&wheel.width>=10,"compact actual picker retains area above bottom readout"))return;if(!h.require(rail.columns===4&&rail.visible&&h.ink()===h.localState&&h.click(h.get("soulPane3Mode_2")),"compact color and mode switch"))return;h.step++;return;}
     if(h.step===10){
       const front=h.get("soulPaneThreeSquareButton_1"),sub=h.get("soulPaneThreeSquareButton_2"),clear=h.get("soulPaneThreeTransparentInk");
       if(!h.require(!p&&front?.visible&&sub?.visible&&clear?.visible&&h.click(sub,sub.width-1,sub.height-1)&&c.frontSlot==="secondary"&&h.click(clear)&&c.selectedAlpha===0&&h.click(front,1,1)&&c.activeSlot==="primary"&&h.click(h.get("soulPane3Mode_1")),"same compact Slider ink controls and transparency"))return;
       h.step=101;return;
     }
     if(h.step===101){if(!h.require(p&&d.movePane(3,"right-inner",0),"actual compact relocation"))return;h.step=102;return;}
     if(h.step===102){if(!h.require(p&&h.ink()===h.localState&&h.source()===h.sourceState&&d.paneLocation(3)==="right-inner","relocation retains independent color and owner"))return;
       h.capture(h.get("soulNumberedPane_3"),"soul-color-bottom-footer");return;}
     if(h.step===103){console.info("SOUL_COLOR_WHEEL_NATIVE_PASS actual_hsv=1 shapes=4 ring=4 sv=4 compact=1 native_mode=1 relocation=1 isolated=1");Qt.quit();}
   }
 }
}
