import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/tesseract" as Spatial
ShellRoot{
 id:h
 property int phase:0
 property int ticks:0
 property var savedBefore:null
 property var initial:null
 property var preview:null
 property bool capturing:false
 TestEvent{id:pointer}
 Spatial.WidgetGeometryStore{id:store}
 Spatial.SpatialWidgetRegistry{id:registry}
 Spatial.SpatialRequestRouter{id:router;registry:registry}
 ProjectorW{
   id:proj;screen:Quickshell.screens[0];geometryStore:store;spatialRouter:router;widgetRegistry:registry
   Spatial.SpatialWidgetRegistration{registry:registry;owner:proj;widgetId:"projector";displayName:"PROJECTOR"}
 }
 Component.onCompleted:store.acceptLoaded(JSON.stringify({version:2,records:{prism:{
    level:"compact",position:{output:"HEADLESS-1",x:120,y:210},positionLocked:false,dimensionLocked:false,keepOpen:false,startupReopen:false}}}))
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r}return null}
 function check(ok,why){if(!ok){console.error("TESS_POSITION_FAIL",phase,why);Qt.exit(1)}return ok}
 function reveal(i){for(let p=i.parent;p;p=p.parent){if(typeof p.contentY==="number"&&p.contentItem){const q=i.mapToItem(p.contentItem,i.width/2,i.height/2);p.contentY=Math.max(0,Math.min(p.contentHeight-p.height,q.y-p.height/2));return true}}return false}
 function capture(field,name){
    h.capturing=true;
    field.grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_TESS_OUT")+"/"+name+".png"),"field capture"))return;h.capturing=false;h.phase++});
 }
 Timer{interval:220;repeat:true;running:true;onTriggered:{
   if(++h.ticks>180){h.check(false,"timeout");return}
   if(h.capturing)return;
   if(h.phase===0){if(!proj.geometryRecovered)return;h.savedBefore=JSON.stringify(store.document);proj.menuOpen=true;h.phase++;return}
   const frame=h.find(proj.contentItem,"projectorWidgetFrame"),cube=h.find(frame,"managedHeaderCube");
   if(!cube)return;
   if(h.phase===1){pointer.mouseClick(cube,cube.width/2,cube.height/2,Qt.MiddleButton,Qt.NoModifier,0);h.phase++;return}
   const field=h.find(frame,"tesseractPositionField"),display=h.find(field,"tesseractPositionDisplay"),mouse=h.find(field,"tesseractPositionPointer"),foot=h.find(field,"tesseractWidgetFootprint");
   if(!field||!display||!mouse||!foot||!field.admitted)return;
   if(h.phase===2){
     if(!h.check(proj.tesseractOpen&&field.available&&field.observed.x===120&&field.observed.y===210
        &&Math.abs(foot.width-proj.implicitWidth*display.scaleFactor)<.01&&Math.abs(foot.height-proj.implicitHeight*display.scaleFactor)<.01,"actual observed owner footprint and pose"))return;
     reveal(field);h.initial=proj.requestedPosition;h.capture(field,"compact-position-map");return;
   }
   if(h.phase===3){
     reveal(field);const x=foot.x+foot.width/2,y=foot.y+foot.height/2;
     pointer.mousePress(mouse,x,y,Qt.LeftButton,Qt.NoModifier,20);
     h.phase=12;return;
   }
   if(h.phase===12){
     if(!h.check(field.dragging,"actual press captured on the position map"))return;
     pointer.mouseMove(mouse,display.width-2,3,80,Qt.LeftButton,Qt.NoModifier);
     h.phase=13;return;
   }
   if(h.phase===13){
     if(!h.check(field.dragging&&field.candidate&&field.candidate.x!==120&&JSON.stringify(proj.requestedPosition)===JSON.stringify(h.initial),"held map preview, owner unchanged"))return;
     h.preview=field.candidate;h.phase=4;return;
   }
   if(h.phase===4){
     pointer.mouseRelease(mouse,display.width-2,3,Qt.LeftButton,Qt.NoModifier,0);h.phase++;return;
   }
   if(h.phase===5){
     if(!h.check(!field.dragging&&proj.requestedPosition.x===h.preview.x&&proj.requestedPosition.y===h.preview.y
        &&field.observed.x===h.preview.x&&field.observed.y===h.preview.y&&JSON.stringify(store.document)===h.savedBefore,
        "exact existing owner's position/margins readback; no unsaved storage write"))return;
     const lock=h.find(frame,"tesseractPositionLock");
     const dimensions=h.find(frame,"tesseractDimensionLock"),help=h.find(frame,"tesseractSizeHelp"),save=h.find(frame,"tesseractGeometrySave");
     if(!h.check(!!lock&&!!dimensions&&!!help&&!!save&&dimensions.parent===help.parent&&help.parent===save.parent
         &&dimensions.x+dimensions.width<=help.x&&help.x+help.width<=save.x
         &&save.x+save.width<=save.parent.width&&save.compactIconOnly
         &&Qt.colorEqual(lock.lockAccent,"#C74EC7")&&Qt.colorEqual(dimensions.lockAccent,"#F2BE4E"),
         "compact actual position and dimension lock / Soul / SD Save placement"))return;
     reveal(lock);pointer.mouseClick(lock,lock.width/2,lock.height/2,Qt.LeftButton,Qt.NoModifier,0);
     h.phase++;return;
   }
   if(h.phase===6){
     const prior=JSON.stringify(proj.requestedPosition);
     pointer.mouseClick(mouse,display.width*.2,display.height*.5,Qt.LeftButton,Qt.NoModifier,0);
     if(!h.check(proj.positionLocked&&!field.available&&JSON.stringify(proj.requestedPosition)===prior,"locked map refuses pointer"))return;
     const lock=h.find(frame,"tesseractPositionLock");
     reveal(lock);pointer.mouseClick(lock,lock.width/2,lock.height/2,Qt.LeftButton,Qt.NoModifier,0);
     const dimension=h.find(frame,"tesseractDimensionLock");
     reveal(dimension);pointer.mouseClick(dimension,dimension.width/2,dimension.height/2,Qt.LeftButton,Qt.NoModifier,0);
     h.phase=10;return;
   }
   if(h.phase===10){
     const menu=h.find(frame,"tesseractMenu"),dimension=h.find(frame,"tesseractDimensionLock");
     if(!h.check(!proj.positionLocked&&proj.dimensionLocked&&dimension.locked&&!menu.dimensionEnabled
         &&!proj.requestChassisLevel("expanded"),"independent actual dimension lock blocks size"))return;
     reveal(dimension);pointer.mouseClick(dimension,dimension.width/2,dimension.height/2,Qt.LeftButton,Qt.NoModifier,0);
     h.phase=11;return;
   }
   if(h.phase===11){
     if(!h.check(!proj.dimensionLocked&&proj.requestChassisLevel("expanded"),"actual dimension unlock permits resize"))return;
     h.phase=7;return;
   }
   if(h.phase===7){
     if(!field.available)return;
     const menu=h.find(frame,"tesseractMenu");
     if(menu.sizeLevel!==1){menu.setLocalSize(1);return;}
     reveal(field);
     if(!h.check(Math.abs(foot.width-proj.implicitWidth*display.scaleFactor)<.01&&Math.abs(foot.height-proj.implicitHeight*display.scaleFactor)<.01,"footprint follows actual resize"))return;
     h.capture(field,"expanded-position-map");return;
   }
   if(h.phase===8){
     const save=h.find(frame,"tesseractGeometrySave"),help=h.find(frame,"tesseractSizeHelp"),dimension=h.find(frame,"tesseractDimensionLock");
     if(!h.check(proj.geometrySaveAvailable&&save.available&&save.compactIconOnly&&dimension.x<help.x&&help.x<save.x
         &&save.x+save.width<=save.parent.width,"expanded adjacent explicit geometry Save"))return;
     reveal(save);pointer.mouseClick(save,save.width/2,save.height/2,Qt.LeftButton,Qt.NoModifier,0);
     h.phase++;return;
   }
   if(h.phase===9){
     if(store.state==="saving")return;
     if(!h.check(JSON.stringify(store.document)!==h.savedBefore,"explicit save persists new position/size"))return;
     console.info("TESS_POSITION_NATIVE_PASS actual Projector direct map, release, readback, lock, resize, explicit save");Qt.quit();
   }
 }}
}
