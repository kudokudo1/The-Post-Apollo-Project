import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property bool busy:false
 property int step:0
 property int ticks:0
 property string layerId:""
 property point releasePoint:Qt.point(0,0)
 property var pixels:null
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{
  id:window;visible:true;width:1400;height:900;color:"#14101f"
  SoulArtworkSampler{id:proof;onCompleted:(t,rgba,w,hh)=>h.pixels=rgba;onRefused:(t,reason)=>h.check(false,reason)}
  SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n)}
 function check(ok,why){if(!ok){console.error("SOUL_AA_POINTER_FAIL",step,why,doc.notice);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok}
 function click(i){if(!i)return false;busy=true;const ok=pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);busy=false;return ok;}
 function grab(label,next){const ink=get("soulArtboardStrokePaint_"+layerId);if(!ink?.paintReady)return false;busy=true;ink.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+label+".png"),"actual viewport paint grab"))return;busy=false;step=next;});return true}
 Timer{interval:140;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>700){h.check(false,"timeout");return;}
  const v=h.get("soulWorkspaceViewport");if(!v)return;
  if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;h.step++;return;}
  if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
   if(!h.check(doc.spawnCanvas(480,360,100,100,meta,"Hard Raster")&&doc.addRasterLayer(),"actual Raster board"))return;
   h.layerId=doc.selectedLayer(doc.selectedBoard).id;
   if(!h.check(h.click(h.get("soulPaneOneSection_2_button_1"))&&layout.setStroke("1:0","thickness",3)&&layout.setAntiAlias("1:0",false,doc.selectedLayer(doc.selectedBoard))&&!layout.antiAliasFor("1:0")&&layout.antiAliasFor("1:1"),"actual Pen per-tool AA owner"))return;
   if(!h.check(!layout.antiAliasAvailable("pixel",doc.selectedLayer(doc.selectedBoard))&&!layout.antiAliasAvailable("1:3",doc.selectedLayer(doc.selectedBoard)),"Pixel and Raster eraser stay hard"))return;
   v.centerSelected();v.zoomCenter(2.5);v.rotateView();v.centerSelected();h.step++;return;}
  if(h.step===2){const b=doc.selectedBoard,p=v.screenAt(b.x+20.3,b.y+20.7),q=v.screenAt(b.x+70.5,b.y+67.3);h.releasePoint=q;h.busy=true;pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,q.x,q.y,100,Qt.LeftButton,Qt.NoModifier);h.busy=false;
   if(!h.check(doc.pendingStroke?.mark.antialias===false&&doc.pendingStroke.mark.points.length>1,"native rotated pointer uses real hard recipe"))return;h.step++;return;}
  if(h.step===3){h.grab("raster-hard-held",4);return;}
  if(h.step===4){h.busy=true;pointer.mouseRelease(v,h.releasePoint.x,h.releasePoint.y,Qt.LeftButton,Qt.NoModifier,0);h.busy=false;h.step++;return;}
  if(h.step===5){if(doc.pendingRaster||v.rasterJob||v.sampleBinding)return;const l=doc.selectedLayer(doc.selectedBoard);if(!h.check(l.content.length>0&&l.content.every(m=>["raster-patch","raster-cut"].includes(m.kind)),"actual Raster transaction settled"))return;h.grab("raster-hard-commit",6);return;}
  if(h.step===6){if(proof.start(6,doc.selectedBoard,[doc.selectedLayer(doc.selectedBoard)],100,100,false))h.step++;return;}
  if(h.step===7){if(!h.pixels)return;const alpha=h.pixels.filter((a,i)=>i%4===3);if(!h.check(alpha.some(a=>a===255)&&alpha.every(a=>a===0||a===255),"exact baked Raster pixel alpha"))return;
   if(!h.check(doc.undoEdit()&&doc.redoEdit()&&doc.selectedLayer(doc.selectedBoard).content.length>0,"real Raster undo redo"))return;
   if(!h.check(doc.addCoverageLayer(1)&&!layout.antiAliasAvailable("1:0",doc.selectedLayer(doc.selectedBoard)),"1-bit layer remains hard"))return;
   console.info("SOUL_AA_POINTER_PASS");h.busy=true;Qt.quit();}
 }}
}
