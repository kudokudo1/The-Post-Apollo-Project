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
     pointer.mousePress(mouse,x,y,Qt.LeftButton,Qt.NoModifier,0);
     pointer.mouseMove(mouse,display.width-2,3,20,Qt.LeftButton,Qt.NoModifier);
     if(!h.check(field.dragging&&field.candidate&&field.candidate.x!==120&&JSON.stringify(proj.requestedPosition)===JSON.stringify(h.initial),"held map preview, owner unchanged"))return;
     h.preview=field.candidate;h.phase++;return;
   }
   if(h.phase===4){
     pointer.mouseRelease(mouse,display.width-2,3,Qt.LeftButton,Qt.NoModifier,0);h.phase++;return;
   }
   if(h.phase===5){
     if(!h.check(!field.dragging&&proj.requestedPosition.x===h.preview.x&&proj.requestedPosition.y===h.preview.y
        &&field.observed.x===h.preview.x&&field.observed.y===h.preview.y&&JSON.stringify(store.document)===h.savedBefore,
        "exact existing owner's position/margins readback; no unsaved storage write"))return;
     if(!h.check(proj.setGeometryLocks(true,false),"actual position lock"))return;
     h.phase++;return;
   }
   if(h.phase===6){
     const prior=JSON.stringify(proj.requestedPosition);
     pointer.mouseClick(mouse,display.width*.2,display.height*.5,Qt.LeftButton,Qt.NoModifier,0);
     if(!h.check(!field.available&&JSON.stringify(proj.requestedPosition)===prior,"locked map refuses pointer"))return;
     if(!h.check(proj.setGeometryLocks(false,false)&&proj.requestChassisLevel("expanded"),"unlock and resize via existing owner"))return;
     h.phase++;return;
   }
   if(h.phase===7){
     if(!field.available)return;reveal(field);
     if(!h.check(Math.abs(foot.width-proj.implicitWidth*display.scaleFactor)<.01&&Math.abs(foot.height-proj.implicitHeight*display.scaleFactor)<.01,"footprint follows actual resize"))return;
     h.capture(field,"expanded-position-map");return;
   }
   if(h.phase===8){
     if(!h.check(proj.geometrySaveAvailable&&proj.saveGeometry(false),"explicit existing geometry Save"))return;
     h.phase++;return;
   }
   if(h.phase===9){
     if(store.state==="saving")return;
     if(!h.check(JSON.stringify(store.document)!==h.savedBefore,"explicit save persists new position/size"))return;
     console.info("TESS_POSITION_NATIVE_PASS actual Projector direct map, release, readback, lock, resize, explicit save");Qt.quit();
   }
 }}
}
