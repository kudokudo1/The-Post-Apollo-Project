import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h;property int step:0;property int ticks:0;property real originalHeight:0;property real shrinkExtent:0;property bool waiting:false
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true} implicitWidth:70;implicitHeight:70;color:"transparent";SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name)}
 function check(ok,label){if(!ok){console.error("SOUL_PANE6_PIN_FAIL",step,label);waiting=true;Qt.exit(1)}return ok}
 function click(item,x,y){return !!item&&pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function capture(item,name,next){waiting=true;item.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"native frame capture"))return;waiting=false;step=next})}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(h.waiting)return;if(++h.ticks>140){h.check(false,"timeout");return}
   if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return}
   const d=window.layoutDraft,a=window.artboardDraft,p=h.get("soulPane6ModeOne"),pane=h.get("soulNumberedPane_6"),footer=h.get("soulPane6ActionFooter"),host=h.get("soulPane6ListHost"),tag=h.get("soulPane6Choice_1"),body=h.get("soulPane6BodyViewport"),list=h.get("soulPane6List");if(!p||!pane||!footer||!host||!tag||!body||!list)return;
   if(h.step===1){d.setExtent("right-inner",160);for(let i=0;i<12;i++)a.addLayer();h.step++;return}
   if(h.step===2){h.originalHeight=pane.height;h.shrinkExtent=Math.ceil(p.minimumBodyHeight(p.width)+pane.height-p.height+8);if(!h.check(!p.bodyOverflow&&h.shrinkExtent<pane.height,"baseline tall enough"))return;h.capture(pane,"p6-pinned-tall",3);return}
   if(h.step===3){d.setPaneExtent(6,h.shrinkExtent);h.step++;return}
   if(h.step===4){const top=tag.mapToItem(p,0,0),bottom=footer.mapToItem(p,0,footer.height);if(!h.check(!p.bodyOverflow&&body.contentY===0&&top.y===0&&Math.abs(bottom.y-p.height)<.1&&host.height>=28&&footer.height===footer.naturalHeight,"complete pinned controls near minimum "+[p.height,p.minimumBodyHeight(p.width),footer.height,host.height]))return;
      const bar=h.get("soulPane6ListScrollbar");if(!h.check(host.overflow&&h.click(bar,bar.width/2,bar.height-1)&&list.contentY>0&&footer.mapToItem(p,0,footer.height).y===bottom.y&&tag.mapToItem(p,0,0).y===top.y,"actual middle scroll preserves both edges"))return;h.capture(pane,"p6-pinned-minimum",5);return}
   if(h.step===5){d.setPaneExtent(6,h.shrinkExtent-85);h.step++;return}
   if(h.step===6){const bar=h.get("soulPane6BodyScrollbar");if(!h.check(p.bodyOverflow&&body.contentHeight>body.height&&bar&&h.click(bar,bar.width/2,bar.height-1),"true shortage enables outer scrollbar"))return;h.step++;return}
   if(h.step===7){const add=h.get("soulPane6SecondRight_1");if(!h.check(body.contentY>0&&Math.abs(footer.mapToItem(p,0,footer.height).y-p.height)<2&&footer.height===footer.naturalHeight&&add.mapToItem(p,0,0).y>=0,"full footer reaches viewport end "+[body.contentY,footer.mapToItem(p,0,footer.height).y,p.height]))return;
      const before=a.layerList(a.selectedBoard).length;if(!h.check(h.click(add)&&a.layerList(a.selectedBoard).length===before+1,"native compact Add Layer pointer"))return;h.capture(pane,"p6-pinned-overflow",8);return}
   if(h.step===8){d.setPaneExtent(6,h.originalHeight);h.step++;return}
   if(h.step===9){if(!h.check(!p.bodyOverflow&&body.contentY===0&&Math.abs(footer.mapToItem(p,0,footer.height).y-p.height)<.1,"re-expand clears stale outer scroll and restaples bottom"))return;h.waiting=true;console.info("SOUL_PANE6_PIN_PASS P6 pinned header/footer and independent list/native compact Add");Qt.quit()}
 }}
}
