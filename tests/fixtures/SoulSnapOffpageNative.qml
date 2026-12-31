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
    property string preview:""
    TestEvent{id:pointer}
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q}return null}
    function get(name){return find(w.contentItem,name)}
    function check(ok,why){if(!ok){console.error("SOUL_SNAP_OFFPAGE_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1))}return ok}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function arm(d,mode){return click(get("soulSnapMode_"+mode))&&d.snapGrid.mode===mode&&click(get("soulSnapReservedStar"))&&d.snapCalibration?.mode===mode}
    function move(v,x,y){const p=v.screenAt(x,y);return check(p.x>1&&p.x<v.width-1&&p.y>1&&p.y<v.height-1,"offpage point reachable in workspace "+p)&&pointer.mouseMove(v,p.x,p.y,20,Qt.NoButton,Qt.NoModifier)}
    function lock(v,x,y){const p=v.screenAt(x,y);return pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0)}
    function doubleLock(v,x,y){const p=v.screenAt(x,y);return pointer.mouseDoubleClickSequence(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0)}
    function geometry(){const g=get("soulSnapGuide");if(!g?.spec)return [];return Snap.guideSegments(g.spec,g.documentWidth,g.documentHeight,[g.offsetX/g.zoom,g.offsetY/g.zoom,(g.offsetX+g.width)/g.zoom,(g.offsetY+g.height)/g.zoom],g.zoom)}
    function dotVisible(){const dot=get("soulSnapOffpageAnchor_0"),host=get("soulSnapOffpageOverlay");return !!dot&&dot.visible&&!dot.computed&&Qt.colorEqual(dot.color,Components.Colors.magenta)&&dot.x>=0&&dot.y>=0&&dot.x+dot.width<host.width&&dot.y+dot.height<host.height}
    function captureAnchor(name,next){waiting=true;get("soulSnapOffpageAnchor_0").grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))return h.check(false,"actual offpage star capture");waiting=false;step=next})}
    function capture(name,next){waiting=true;get("soulSnapGuide").grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))return h.check(false,"capture");waiting=false;step=next})}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
      // QtTest pointer helpers process events while running; never let
      // another timer tick re-enter a multi-click stage and skip its capture.
      if(h.waiting||h.executing)return;h.executing=true;
      try { if(++h.ticks>220){h.check(false,"timeout");return}
      const d=w.layoutDraft,a=w.artboardDraft,v=h.get("soulWorkspaceViewport"),p=w.layoutPreferences;
      if(h.step===18){if(p.saving)return;if(!h.check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"cold receipt saved"))return;console.info("SOUL_SNAP_OFFPAGE_PASS write");Qt.quit();return}
      if(!p.loaded||!v||!h.get("soulSnapRail"))return;
      if(h.phase==="read"){
        if(!h.check(p.ready&&d.snapGrid.mode===8&&d.snapGrid.perspective.points.length===4&&d.snapGrid.perspective.points[0][0]<0&&d.snapGrid.perspective.points[1][0]>1&&d.snapGrid.perspective.points[2][1]<0&&d.snapGrid.perspective.points[3][1]>1&&d.snapGrid.circle.points[0][0]<0&&d.snapGrid.arc.points[0][0]<0&&d.snapGrid.room.y<0&&d.snapGrid.radial.x<0&&!d.snapCalibration,"cold actual off-page saved values"))return;
        console.info("SOUL_SNAP_OFFPAGE_PASS read");Qt.quit();return
      }
      if(h.step===0){a.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};v.zoomCenter(.4);v.centerSelected();h.step++;return}
      if(h.step===1){if(!h.check(h.arm(d,5),"circle explicit star")||!h.move(v,430,650))return;h.step++;return}
      if(h.step===2){if(!h.check(d.snapCalibration.hover[0]<0&&h.dotVisible()&&h.geometry().length>0,"off-page center hover and real clipped rings"))return;h.lock(v,430,650);h.move(v,620,650);h.step++;return}
      if(h.step===3){if(!h.check(h.geometry().length>0&&h.dotVisible(),"off-page circle spacing hover"))return;h.preview=JSON.stringify(h.geometry());h.captureAnchor("snap-offpage-anchor-preview",30);return}
      if(h.step===30){h.capture("snap-offpage-circle",4);return}
      if(h.step===4){h.lock(v,620,650);h.step++;return}
      if(h.step===5){if(!h.check(!d.snapCalibration&&d.snapGrid.circle.points[0][0]<0&&JSON.stringify(h.geometry())===h.preview&&h.dotVisible(),"off-page circle exact saved guide"))return;h.captureAnchor("snap-offpage-anchor-committed",50);return;}
      if(h.step===50){if(!h.check(h.arm(d,7),"arc star")||!h.move(v,450,650))return;h.lock(v,450,650);h.move(v,650,570);h.step=6;return}
      if(h.step===6){if(!h.check(d.snapCalibration.points.length===1&&h.geometry().length>0,"offpage arc shows second-point preview"))return;h.lock(v,650,570);h.move(v,850,650);h.step++;return}
      if(h.step===7){if(!h.check(d.snapCalibration.hover[0]>1&&h.geometry().length>0,"offpage arc final clipped preview"))return;h.lock(v,850,650);h.step++;return}
      if(h.step===8){if(!h.check(d.snapGrid.arc.points[0][0]<0&&d.snapGrid.arc.points[2][0]>1,"arc off-page points retained"))return;if(!h.check(h.arm(d,4),"radial star")||!h.move(v,450,650))return;h.step++;return}
      if(h.step===9){if(!h.check(h.dotVisible()&&h.geometry().length>0,"offpage radial rays preview"))return;h.lock(v,450,650);h.step++;return}
      if(h.step===10){if(!h.check(d.snapGrid.radial.x<0,"radial outside retained"))return;if(!h.check(h.arm(d,9),"room star")||!h.move(v,650,450))return;h.step++;return}
      if(h.step===11){if(!h.check(h.dotVisible()&&h.geometry().length>0,"offpage room horizon still paints actual floor"))return;h.lock(v,650,450);h.step++;return}
      if(h.step===12){if(!h.check(d.snapGrid.room.y<0,"room outside retained"))return;if(!h.check(h.arm(d,8),"Point star")||!h.move(v,450,650))return;h.step++;return}
      if(h.step===13){if(!h.check(h.dotVisible()&&h.geometry().length>0,"Point outside first real guide"))return;h.lock(v,450,650);h.move(v,850,650);h.lock(v,850,650);h.move(v,650,450);h.lock(v,650,450);h.move(v,650,850);h.step++;return}
      if(h.step===14){if(!h.check(d.snapCalibration.points.length===3&&d.snapCalibration.hover[1]>1&&h.geometry().length>0,"three staged offpage and fourth hover"))return;h.preview=JSON.stringify(h.geometry());h.capture("snap-offpage-point",15);return}
      if(h.step===15){h.doubleLock(v,650,850);h.step++;return}
      if(h.step===16){if(!h.check(!d.snapCalibration&&d.snapGrid.perspective.points.length===4&&JSON.stringify(h.geometry())===h.preview&&h.dotVisible(),"four offpage points saved with exact real guide"))return;if(!h.check(a.selectedLayer(a.selectedBoard).content.length===0,"offpage calibration never draws ink"))return;h.step++;return}
      if(h.step===17){w.requestClose();h.step++;return}
      } finally { h.executing=false; }
    }}
}
