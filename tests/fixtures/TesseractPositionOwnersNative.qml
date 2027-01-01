import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
 id:h
 property int phase:0
 property int ticks:0
 property bool deckCase:Quickshell.env("PA_TESS_OWNER")==="deck"
 property var target:null
 property var owner:deckCase?deckLoader.item:shelfLoader.item
 property string frameName:deckCase?"mediaDeckHousingFrame":"shelfPanel"
 TestEvent{id:pointer}
 Loader{id:shelfLoader;active:!h.deckCase;sourceComponent:CredenzaW{screen:Quickshell.screens[0];menuOpen:true}}
 Loader{id:deckLoader;active:h.deckCase;sourceComponent:MediaDeckW{screen:Quickshell.screens[0];resizePreferencesEnabled:true;transportMode:"mpris";panelLeftMargin:200;menuOpen:true}}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r}return null}
 function check(ok,why){if(!ok){console.error("TESS_OTHER_FAIL",deckCase,phase,why);Qt.exit(1)}return ok}
 function reveal(i){for(let p=i.parent;p;p=p.parent){if(typeof p.contentY==="number"&&p.contentItem){const q=i.mapToItem(p.contentItem,i.width/2,i.height/2);p.contentY=Math.max(0,Math.min(p.contentHeight-p.height,q.y-p.height/2));return true}}return false}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(++h.ticks>180){h.check(false,"timeout");return}
   const frame=h.find(h.owner?.contentItem,h.frameName),cube=h.find(frame,"managedHeaderCube");
   if(!frame)return;
   if(h.phase===0){
      if(h.deckCase){
         // Current Hi-Fi has a physical context tray; the old header
         // cube is intentionally hidden. Use its existing source owner.
         if(!h.owner.contextTrayManualOpen){h.owner.contextTrayManualOpen=true;return}
         h.owner.chooseContextTrayRoot("tesseract");
         if(!frame.managedManagementOpen)return;
      }else{
         if(!cube)return;
         pointer.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,0);
      }
      h.phase++;return;
   }
   const field=h.find(h.deckCase?h.owner.contentItem:frame,"tesseractPositionField"),display=h.find(field,"tesseractPositionDisplay"),mouse=h.find(field,"tesseractPositionPointer"),foot=h.find(field,"tesseractWidgetFootprint");
   if(!field||!display||!mouse||!foot||!field.admitted)return;
   if(h.phase===1){
     if(!h.check(field.available&&field.snapshot.width===(h.deckCase?frame.width:frame.geometryFootprint.width)&&field.snapshot.height===(h.deckCase?frame.height:frame.geometryFootprint.height),"exact mounted footprint"))return;
     reveal(field);
     const x=foot.x+foot.width/2,y=foot.y+foot.height/2;
     pointer.mousePress(mouse,x,y,Qt.LeftButton,Qt.NoModifier,0);
     pointer.mouseMove(mouse,display.width*.55,display.height*.48,20,Qt.LeftButton,Qt.NoModifier);
     if(!h.check(field.dragging&&field.candidate,"actual held map preview"))return;
     h.target=field.candidate;pointer.mouseRelease(mouse,display.width*.55,display.height*.48,Qt.LeftButton,Qt.NoModifier,0);h.phase++;return;
   }
   if(h.phase===2){
     if(!h.check(field.observed.x===h.target.x&&field.observed.y===h.target.y,"actual owner margins readback "+JSON.stringify({observed:field.observed,target:h.target})))return;
     console.info("TESS_OTHER_NATIVE_PASS actual "+(h.deckCase?"Hi-Fi":"Credenza")+" map");Qt.quit()
   }
 }}
}
