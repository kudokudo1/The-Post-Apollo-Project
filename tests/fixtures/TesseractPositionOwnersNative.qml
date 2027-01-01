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
     const surface=h.deckCase?h.owner.contentItem:frame;
     const pos=h.find(surface,"tesseractPositionLock"),size=h.find(surface,"tesseractDimensionLock"),save=h.find(surface,"tesseractGeometrySave"),help=h.find(surface,"tesseractSizeHelp");
     console.info("TESS_LOCK_LAYOUT",JSON.stringify({deck:h.deckCase,pos:!!pos,size:!!size,save:!!save,help:!!help,posAvailable:pos?.available,sizeAvailable:size?.available,same:size?.parent===save?.parent,saveX:save?.x,saveW:save?.width,rowW:save?.parent.width,helpX:help?.x,sizeX:size?.x,physical:h.find(surface,"tesseractMenu")?.trayPhysicalManagement}));
     if(!h.check(!!pos&&!!size&&!!save&&pos.available&&size.available&&size.parent===save.parent
         &&save.x+save.width<=save.parent.width&&save.compactIconOnly
         &&(h.deckCase?!help:!!help&&size.x<help.x&&help.x<save.x),
         "actual independent lock and Save icons fit ordinary or physical tray Help row"))return;
     reveal(pos);pointer.mouseClick(pos,pos.width/2,pos.height/2,Qt.LeftButton,Qt.NoModifier,0);
     h.phase=3;return;
   }
   if(h.phase===3){
     const surface=h.deckCase?h.owner.contentItem:frame;
     const pos=h.find(surface,"tesseractPositionLock"),size=h.find(surface,"tesseractDimensionLock");
     if(!h.check(pos.locked&&!field.available&&!size.locked,"actual position lock gates only movement"))return;
     reveal(pos);pointer.mouseClick(pos,pos.width/2,pos.height/2,Qt.LeftButton,Qt.NoModifier,0);
     reveal(size);pointer.mouseClick(size,size.width/2,size.height/2,Qt.LeftButton,Qt.NoModifier,0);
     h.phase=4;return;
   }
   if(h.phase===4){
     const surface=h.deckCase?h.owner.contentItem:frame;
     const size=h.find(surface,"tesseractDimensionLock"),menu=h.find(surface,"tesseractMenu");
     if(!h.check(size.locked&&field.available&&!menu.dimensionEnabled,"actual independent dimension lock gates only size"))return;
     reveal(size);pointer.mouseClick(size,size.width/2,size.height/2,Qt.LeftButton,Qt.NoModifier,0);
     h.phase=5;return;
   }
   if(h.phase===5){
     if(!h.check(field.available&&field.snapshot.width===(h.deckCase?frame.width:frame.geometryFootprint.width)&&field.snapshot.height===(h.deckCase?frame.height:frame.geometryFootprint.height),"exact mounted footprint"))return;
     reveal(field);
     const x=foot.x+foot.width/2,y=foot.y+foot.height/2;
     pointer.mousePress(mouse,x,y,Qt.LeftButton,Qt.NoModifier,0);
     pointer.mouseMove(mouse,display.width*.55,display.height*.48,20,Qt.LeftButton,Qt.NoModifier);
     if(!h.check(field.dragging&&field.candidate,"actual held map preview"))return;
     h.target=field.candidate;pointer.mouseRelease(mouse,display.width*.55,display.height*.48,Qt.LeftButton,Qt.NoModifier,0);h.phase=2;return;
   }
   if(h.phase===2){
     if(!h.check(field.observed.x===h.target.x&&field.observed.y===h.target.y,"actual owner margins readback "+JSON.stringify({observed:field.observed,target:h.target})))return;
     console.info("TESS_OTHER_NATIVE_PASS actual "+(h.deckCase?"Hi-Fi":"Credenza")+" map");Qt.quit()
   }
 }}
}
