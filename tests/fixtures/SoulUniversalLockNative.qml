import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0;property int ticks:0;property bool saving:false;property string layerId:"";property string before:""
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
    implicitWidth:70;implicitHeight:70;color:"transparent"
    SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const q=find(c,n);if(q)return q;}return null}
 function get(n){return find(window.contentItem,n)}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function check(ok,msg){if(!ok){console.error("SOUL_UNIVERSAL_LOCK_FAIL",step,msg);Qt.exit(1)}return ok}
 function capture(i,name,next){saving=true;i.grabToImage(im=>{if(!h.check(im.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture"))return;h.saving=false;h.step=next;})}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(h.saving)return;if(++h.ticks>150){h.check(false,"timeout");return;}
  if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
  const a=window.artboardDraft,d=window.layoutDraft,view=get("soulWorkspaceViewport"),lock=get("soulPane6LowerButton_4"),glyph=find(lock,"universalLockGlyph");
  if(!view||!lock||!glyph)return;
  if(h.step===1){d.setExtent("right-inner",220);a.resizeSelected(120);view.centerSelected();const layer=a.selectedLayer(a.selectedBoard);if(!layer)return;
   h.layerId=layer.id;if(!h.check(a.beginStroke(30,30,"#ff0000",12,100)&&a.commitStroke(),"actual unlocked mark"))return;h.before=JSON.stringify(a.selectedLayer(a.selectedBoard).content);h.step++;return;}
  if(h.step===2){if(!lock.visible)return;if(!h.check(lock.available&&!lock.locked&&lock.label==="🗝"&&glyph.text==="🗝"&&lock.contentGlowSource===null,"actual fourth P6 shared key"))return;h.capture(glyph,"soul-key-face",3);return;}
  if(h.step===3){h.capture(lock,"soul-key-button",4);return;}
  if(h.step===4){if(!h.check(h.click(lock)&&a.selectedLayer(a.selectedBoard).locked&&lock.locked&&glyph.text==="🔒︎","actual layer owner locked by pointer"))return;h.step++;return;}
  if(h.step===5){if(!h.check(!a.beginStroke(45,45,"#00ff00",9,100)&&JSON.stringify(a.selectedLayer(a.selectedBoard).content)===h.before,"locked artwork refuses brush mutation"))return;h.capture(glyph,"soul-lock-face",6);return;}
  if(h.step===6){h.capture(lock,"soul-lock-button",7);return;}
  if(h.step===7){if(!h.check(h.click(lock)&&!a.selectedLayer(a.selectedBoard).locked&&!lock.locked&&a.beginStroke(60,60,"#00ff00",9,100)&&a.commitStroke()&&JSON.stringify(a.selectedLayer(a.selectedBoard).content)!==h.before,"actual unlock restores artwork writes"))return;console.info("SOUL_UNIVERSAL_LOCK_PASS");Qt.quit();}
 }}
}
