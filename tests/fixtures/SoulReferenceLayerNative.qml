import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property string refId:""
 property string targetId:""
 property string clippedBase:""
 property var refContent:null
 property var pixels:null
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{
  id:window;visible:true;width:1500;height:950;color:"#14101f"
  SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
  SoulArtworkSampler{id:proof;onCompleted:(t,rgba,w,hh)=>h.pixels=rgba;onRefused:(t,reason)=>h.check(false,reason)}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n)}
 function check(ok,why){if(!ok){console.error("SOUL_REFERENCE_FAIL",step,why);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){if(!i)return false;busy=true;const yes=pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);busy=false;return yes;}
 function point(v,x,y){const b=doc.selectedBoard,p=v.screenAt(b.x+x,b.y+y);if(!check(p.x>=0&&p.y>=0&&p.x<v.width&&p.y<v.height,"actual point on viewport"))return false;busy=true;const yes=pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);busy=false;return yes;}
 function rect(x,y,w,hh){return Array.from({length:hh},(_,i)=>({x:x,y:y+i,w:w}));}
 function ring(){let out=[];for(let y=1600;y<1648;y++){if(y<1604||y>=1644)out.push({x:1000,y:y,w:48});else out.push({x:1000,y:y,w:4},{x:1044,y:y,w:4});}return out;}
 function layer(id){return doc.layerList(doc.selectedBoard).find(l=>l.id===id)}
 Timer{interval:180;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>1000){h.check(false,"timeout "+doc.notice);return;}
  const v=h.get("soulWorkspaceViewport");if(!v)return;
  if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;h.step++;return;}
  if(h.step===1){const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(doc.spawnCanvas(1240,1754,2480,3508,meta,"Reference A4")&&doc.commitRegion(h.ring(),{kind:"solid",color:"#000000",opacity:100}),"actual A4 lineart ring"))return;layout.setExtent("right-inner",280);layout.setPaneExtent(6,630);v.centerSelected();h.refId=doc.selectedLayer(doc.selectedBoard).id;h.refContent=JSON.stringify(h.layer(h.refId).content);h.step++;return;}
  if(h.step===2){const button=h.get("soulLayerReferenceAction");if(!button?.visible)return;if(!h.check(h.click(button)&&h.layer(h.refId).referenceLayer===true&&doc.undoEdit()&&!h.layer(h.refId).referenceLayer&&doc.redoEdit()&&h.layer(h.refId).referenceLayer,"actual top action and undo/redo"))return;
   if(!h.check(doc.addLayer()&&doc.commitRegion(h.rect(1022,1604,4,40),{kind:"solid",color:"#000000",opacity:100})&&doc.addLayer(),"unrelated barrier and separate target"))return;h.targetId=doc.selectedLayer(doc.selectedBoard).id;h.step++;return;}
  if(h.step===3){if(!h.check(h.click(h.get("soulPaneOneSection_3_button_2"))&&v.wandActive&&doc.setRegionSampleMode("reference"),"actual Wand Reference source"))return;doc.wandTolerance=0;h.step++;return;}
  if(h.step===4){if(!h.check(h.point(v,1010,1620)&&v.regionJob,"actual tiled reference Wand pointer"))return;h.step++;return;}
  if(h.step===5){if(v.regionJob)return;const area=doc.activeRegion;if(!h.check(area?.pixels===1600&&area.bounds.x===1004&&area.bounds.y===1604&&area.bounds.w===40&&area.bounds.h===40,"exact 40x40 interior across tile edge; unrelated barrier ignored "+JSON.stringify(area?.bounds)))return;
   doc.clearRegion();if(!h.check(doc.setRegionSampleMode("visible"),"visible control"))return;h.step++;return;}
  if(h.step===6){if(!h.check(h.point(v,1010,1620)&&v.regionJob,"visible all comparison"))return;h.step++;return;}
  if(h.step===7){if(v.regionJob)return;if(!h.check(doc.activeRegion?.pixels===720,"visible barrier actually divides ring "+doc.activeRegion?.pixels))return;doc.clearRegion();
   if(!h.check(h.click(h.get("soulPaneOneSection_3_button_3"))&&v.bucketActive&&doc.setRegionSampleMode("reference")&&layout.colorDraft.selectHex("#ff0000"),"actual Bucket Reference source"))return;h.step++;return;}
  if(h.step===8){if(!h.check(h.point(v,1010,1620)&&v.regionJob,"actual Bucket pointer"))return;h.step++;return;}
  if(h.step===9){if(v.regionJob||doc.pendingRaster||v.rasterJob)return;if(!h.check(JSON.stringify(h.layer(h.refId).content)===h.refContent&&doc.selectedLayer(doc.selectedBoard).id===h.targetId&&h.layer(h.targetId).content.length>0,"fill only target, reference untouched"))return;
   if(!h.check(proof.start(9,doc.selectedBoard,[h.layer(h.targetId)],48,48,false,1000,1600),"actual target-only sample"))return;h.step++;return;}
  if(h.step===10){if(!h.pixels)return;function rgba(x,y){const i=(y*48+x)*4;return h.pixels.slice(i,i+4);}
   if(!h.check(JSON.stringify(rgba(24,20))==="[255,0,0,255]"&&rgba(0,20)[3]===0,"actual target RGBA fills through unrelated barrier, ring exterior empty"))return;
   const b=doc.selectedBoard;doc.setLayerVisible(h.refId,false);if(!h.check(!doc.regionSource(doc.selectedBoard,doc.selectedLayer(doc.selectedBoard),"reference").ok,"hidden reference refuses, never all-layer fallback"))return;
   const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
   if(!h.check(doc.spawnCanvas(100,100,80,80,meta,"Clip reference")&&doc.commitRegion(h.rect(10,10,20,20),{kind:"solid",color:"#000000",opacity:100}),"actual clip base"))return;h.clippedBase=doc.selectedLayer(doc.selectedBoard).id;
   if(!h.check(doc.addLayer()&&doc.commitRegion(h.rect(0,0,40,40),{kind:"solid",color:"#ff0000",opacity:100})&&doc.toggleLayerClip()&&doc.toggleReferenceLayer(),"actual clipped reference"))return;
   if(!h.check(!doc.regionSource(doc.selectedBoard,doc.selectedLayer(doc.selectedBoard),"reference").ok,"unmarked clip base refused"))return;
   if(!h.check(doc.toggleLayerMask()&&doc.beginStroke(20,20,"#000000",10,100,"pen")&&doc.commitStroke()&&doc.toggleLayerMask()&&doc.selectLayer(h.clippedBase)&&doc.toggleReferenceLayer(),"actual clip and mask"))return;
   const p=doc.regionSource(doc.selectedBoard,doc.selectedLayer(doc.selectedBoard),"reference");h.pixels=null;
   if(!h.check(p.ok&&p.layers.length===2&&proof.start(11,doc.selectedBoard,p.layers,40,40,p.groups,0,0),"actual masked/clipped reference sample"))return;h.step++;return;}
  if(h.step===11){if(!h.pixels)return;function rgba(x,y){const i=(y*40+x)*4;return h.pixels.slice(i,i+4);}
   if(!h.check(JSON.stringify(rgba(12,12))==="[255,0,0,255]"&&JSON.stringify(rgba(20,20))==="[0,0,0,255]"&&rgba(3,3)[3]===0,"exact native clip and mask alpha"))return;
   console.info("SOUL_REFERENCE_PASS");h.busy=true;Qt.quit();}
 }}
}
