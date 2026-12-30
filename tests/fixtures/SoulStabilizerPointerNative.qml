import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property bool busy:false
 property int step:0
 property int ticks:0
 property var held:null
 property point releasePoint:Qt.point(0,0)
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{
  id:window;visible:true;width:1400;height:900;color:"#14101f"
  SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,why){if(!ok){console.error("SOUL_STABILIZER_POINTER_FAIL",step,why,doc.notice);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){if(!i)return false;busy=true;const ok=pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);busy=false;return ok;}
 function dragHeld(v,points){const b=doc.selectedBoard,screen=points.map(p=>v.screenAt(b.x+p[0],b.y+p[1]));busy=true;
  pointer.mousePress(v,screen[0].x,screen[0].y,Qt.LeftButton,Qt.NoModifier,0);
  for(const p of screen.slice(1))pointer.mouseMove(v,p.x,p.y,35,Qt.LeftButton,Qt.NoModifier);
  releasePoint=screen[screen.length-1];busy=false;}
 function release(v){busy=true;pointer.mouseRelease(v,releasePoint.x,releasePoint.y,Qt.LeftButton,Qt.NoModifier,0);busy=false;}
 Timer{interval:160;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>700){h.check(false,"timeout");return;}
  const v=h.get("soulWorkspaceViewport");if(!v)return;
  if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;h.step++;return;}
  if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
   if(!h.check(doc.spawnCanvas(480,360,100,100,meta,"Stabilizer pointer")&&h.click(h.get("soulPaneOneSection_2_button_1"))&&layout.setStroke("1:0","thickness",3)&&layout.setStabilizer("1:0",100)&&layout.stabilizerFor("1:1")===0,"actual independent Pen stabilizer"))return;
   v.centerSelected();v.zoomCenter(2.5);v.rotateView();v.centerSelected();h.step++;return;}
  if(h.step===2){h.dragHeld(v,[[20,45],[30,55],[40,45],[50,55],[60,45],[70,55],[80,45]]);const m=doc.pendingStroke?.mark;
   if(!h.check(m?.stabilizer===100&&m.points.length>3&&Math.abs(m.points[m.points.length-1][0]-80)<1&&Math.abs(m.points[m.points.length-1][1]-45)<1,"actual rotated pointer stabilized path and current endpoint"))return;h.held=JSON.stringify(m);h.step++;return;}
  if(h.step===3){h.release(v);const content=doc.selectedLayer(doc.selectedBoard).content;if(!h.check(content.length===1&&JSON.stringify(content[0])===h.held,"no release jump under rotated camera"))return;
   const id=doc.selectedBoard.id;if(!h.check(layout.selectSnapMode(2)&&layout.armSnap(2,id)&&layout.updateSnapCalibration(id,50,50,100,100)&&layout.commitSnapCalibration(id),"actual snap enabled"))return;h.step++;return;}
  if(h.step===4){h.dragHeld(v,[[20,25],[45,62],[80,75]]);
   if(!h.check(v.snapStrokeContext!==null&&doc.pendingStroke?.mark.stabilizer===undefined,"snap bypasses stabilizer, exact constraint retained"))return;h.release(v);if(!h.check(layout.selectSnapMode(1),"snap off"))return;h.step++;return;}
  if(h.step===5){if(!h.check(h.click(h.get("soulPaneOneSection_2_button_3"))&&layout.setStroke("1:2","thickness",15)&&layout.setBrushHardness(1)&&layout.setBrushDensity(75)&&layout.setSoftEdge("1:2",false,doc.selectedLayer(doc.selectedBoard))&&layout.setAntiAlias("1:2",false,doc.selectedLayer(doc.selectedBoard)),"actual independent Brush options"))return;
    h.dragHeld(v,[[20,25],[50,30],[80,25]]);
    const m=doc.pendingStroke?.mark;if(!h.check(m?.softEdge===false&&m.brush.hardness===1&&m.brush.density===75&&m.antialias===false,"actual pointer preserves authored hardness/density and independent AA"))return;
    h.release(v);if(!h.check(layout.setSoftEdge("1:2",true,doc.selectedLayer(doc.selectedBoard))&&layout.brushHardness===1&&layout.brushDensity===75,"re-enable restores original softness, no mutation"))return;
    if(!h.check(layout.stabilizerFor("1:0")===100&&!layout.stabilizerAvailable("pixel")&&layout.softEdgeAvailable("pixel",doc.selectedLayer(doc.selectedBoard))&&!layout.softEdgeFor("pixel"),"per-tool independence and default hard Pixel"))return;
    console.info("SOUL_STABILIZER_POINTER_PASS");h.busy=true;Qt.quit();}
 }}
}
