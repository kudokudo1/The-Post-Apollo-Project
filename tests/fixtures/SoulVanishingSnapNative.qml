import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.components as Components
import "widgets"
import "widgets/SoulSnapGeometry.js" as Snap
ShellRoot {
    id:h
    property string phase:Quickshell.env("SOUL_SNAP_PHASE")||"write"
    property int step:0
    property int ticks:0
    property bool waiting:false
    property bool executing:false
    property string before:""
    property string prior:""
    property string preview:""
    TestEvent{id:pointer}
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;TestEvent{id:keys}}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q}return null}
    function get(name){return find(w.contentItem,name)}
    function check(ok,why){if(!ok){console.error("SOUL_VANISHING_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1))}return ok}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function arm(d){return click(get("soulSnapMode_6"))&&d.snapGrid.mode===6&&click(get("soulSnapReservedStar"))&&d.snapCalibration?.mode===6}
    function move(v,x,y){const p=v.screenAt(x,y);return check(p.x>1&&p.x<v.width-1&&p.y>1&&p.y<v.height-1,"reference reachable "+p)&&pointer.mouseMove(v,p.x,p.y,20,Qt.NoButton,Qt.NoModifier)}
    function lock(v,x,y){const p=v.screenAt(x,y);return pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0)}
    function draw(v,x,y,xx,yy){const a=v.screenAt(x,y),b=v.screenAt(xx,yy);pointer.mousePress(v,a.x,a.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,b.x,b.y,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,b.x,b.y,Qt.LeftButton,Qt.NoModifier,0)}
    function geometry(){const g=get("soulSnapGuide");if(!g?.spec)return [];return Snap.guideSegments(g.spec,g.documentWidth,g.documentHeight,[g.offsetX/g.zoom,g.offsetY/g.zoom,(g.offsetX+g.width)/g.zoom,(g.offsetY+g.height)/g.zoom],g.zoom)}
    function capture(name,next){waiting=true;get("soulSnapGuide").grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))return h.check(false,"capture");waiting=false;step=next})}
    function marks(a){return a.selectedLayer(a.selectedBoard).content}
    function savedOthers(d){const s=JSON.parse(JSON.stringify(d.snapGrid));delete s.mode;delete s.vanish;return JSON.stringify(s)}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
      // QtTest pointer helpers process events while running; never let
      // another timer tick re-enter a multi-click stage and skip its capture.
      if(h.waiting||h.executing)return;h.executing=true;
      try { if(++h.ticks>240){h.check(false,"timeout");return}
      const d=w.layoutDraft,a=w.artboardDraft,v=h.get("soulWorkspaceViewport"),p=w.layoutPreferences;
      if(h.step===18){if(p.saving)return;if(!h.check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"cold receipt saved"))return;console.info("SOUL_VANISHING_PASS write");Qt.quit();return}
      if(!p.loaded||!v||!h.get("soulSnapRail"))return;
      if(h.phase==="read"){
        if(!h.check(p.ready&&d.snapGrid.mode===6&&Snap.vanishingGeometry(d.snapGrid.vanish.points,300,300)?.kind==="parallel"&&d.snapGrid.vanish.points.length===4&&!d.snapCalibration,"cold four references and correct parallel limit"))return;
        console.info("SOUL_VANISHING_PASS read");Qt.quit();return
      }
      if(h.step===0){a.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};v.zoomCenter(.4);v.centerSelected();h.before=h.savedOthers(d);h.prior=JSON.stringify(d.snapGrid.vanish);h.step++;return}
      if(h.step===1){if(!h.check(h.get("soulSnapMode_6").x<h.get("soulSnapMode_4").x&&h.get("soulSnapMode_5").x<h.get("soulSnapMode_3").x&&h.arm(d),"actual new slot3 and former Hash moves slot6"))return;h.move(v,450,780);h.step++;return}
      if(h.step===2){if(!h.check(d.snapCalibration.hover[0]<0&&h.geometry().length===0&&h.get("soulSnapOffpageAnchor_0")&&JSON.stringify(d.snapGrid.vanish)===h.prior,"first hover anchor only and no prior fabricated grid"))return;h.lock(v,450,780);h.move(v,520,650);h.step++;return}
      if(h.step===3){if(!h.check(d.snapCalibration.points.length===1&&h.geometry().length===1,"second hover actual first reference segment"))return;h.lock(v,520,650);h.move(v,850,780);h.step++;return}
      if(h.step===4){if(!h.check(d.snapCalibration.points.length===2&&h.geometry().length===1&&JSON.stringify(d.snapGrid.vanish)===h.prior,"third independent point, first line retained"))return;h.lock(v,850,780);h.move(v,780,650);h.step++;return}
      if(h.step===5){const q=d.snapCalibration,g=Snap.vanishingGeometry(q.previewValue.points,300,300);
          const host=h.get("soulSnapOffpageOverlay"),derivedIndex=host.points.findIndex(p=>p.computed),derived=h.get("soulSnapOffpageAnchor_"+derivedIndex);
          if(!h.check(derivedIndex>=0&&derived?.computed&&Qt.colorEqual(derived.color,Components.Colors.orange)&&q.points.length===3&&g.kind==="finite"&&g.point[1]<0&&h.geometry().length>20&&h.marks(a).length===0,"fourth hover exact offpage derived fan"))return;h.preview=JSON.stringify(h.geometry());h.capture("snap-vanishing-finite",6);return}
      if(h.step===6){h.lock(v,780,650);h.step++;return}
      if(h.step===7){if(!h.check(!d.snapCalibration&&JSON.stringify(h.geometry())===h.preview&&h.savedOthers(d)===h.before,"finite commit exact preview and other calibrations untouched"))return;h.prior=JSON.stringify(d.snapGrid.vanish);h.draw(v,610,660,650,600);h.step++;return}
      if(h.step===8){const mark=h.marks(a)[0],vp=Snap.vanishingIntersection(d.snapGrid.vanish.points,300,300),start=mark?.points[0];
          if(!h.check(mark?.points.length>=2&&mark.points.every(q=>Math.abs((q[0]-vp[0])*(start[1]-vp[1])-(q[1]-vp[1])*(start[0]-vp[0]))<180),"actual finite Pencil converges toward intersection "+JSON.stringify(mark)))return;
          if(!h.check(h.click(h.get("soulSnapMode_3"))&&d.snapGrid.mode===3&&h.savedOthers(d)===h.before&&h.click(h.get("soulSnapMode_6"))&&JSON.stringify(d.snapGrid.vanish)===h.prior,"actual Hash moved but same saved geometry"))return;
          if(!h.check(h.arm(d),"recalibrate"))return;h.lock(v,550,550);h.lock(v,700,550);h.lock(v,550,750);h.move(v,550,750);h.step++;return}
      if(h.step===9){if(!h.check(!d.snapCalibration.ready&&d.snapCalibration.points.length===3,"zero-length second line refused"))return;v.forceActiveFocus();keys.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return}
      if(h.step===10){if(!h.check(!d.snapCalibration&&JSON.stringify(d.snapGrid.vanish)===h.prior&&h.marks(a).length===1,"cancel retains finite calibration"))return;
          if(!h.check(h.arm(d),"parallel recalibrate"))return;h.lock(v,450,550);h.lock(v,750,550);h.lock(v,850,650);h.move(v,550,650);h.step++;return;}
      if(h.step===11){const q=d.snapCalibration,g=Snap.vanishingGeometry(q.previewValue.points,300,300);
          if(!h.check(q.ready&&g.kind==="parallel"&&h.geometry().length>=3&&h.geometry().every(pair=>Math.abs(pair[0][1]-pair[1][1])<.1),"actual parallel limit preview, reversed second segment"))return;
          h.preview=JSON.stringify(h.geometry());h.capture("snap-vanishing-parallel",12);return}
      if(h.step===12){h.lock(v,550,650);h.step++;return}
      if(h.step===13){if(!h.check(!d.snapCalibration&&JSON.stringify(h.geometry())===h.preview&&h.savedOthers(d)===h.before,"parallel commit exact preview"))return;h.draw(v,560,680,710,720);h.step++;return}
      if(h.step===14){const mark=h.marks(a)[1];if(!h.check(h.marks(a).length===2&&mark.points.length>=2&&mark.points.every(q=>Math.abs(q[1]-mark.points[0][1])<.2),"actual Pencil parallel direction through exact press, no calibration marks"))return;h.step=17;return;}
      if(h.step===17){w.requestClose();h.step++;return}
      } finally { h.executing=false; }
    }}
}
