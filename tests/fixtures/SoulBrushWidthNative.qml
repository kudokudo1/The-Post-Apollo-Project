import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property var bytes:null
 property string layerId:""
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{
  id:window;visible:true;width:1400;height:900
  SoulArtworkSampler{id:sampler;onCompleted:(token,rgba,w,hh)=>h.bytes=rgba;onRefused:(token,reason)=>h.check(false,reason)}
  SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function check(ok,label){if(!ok){console.error("SOUL_BRUSH_WIDTH_FAIL",label);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function sample(x,y,w,hh){bytes=null;return sampler.start(step,doc.selectedBoard,[doc.selectedLayer(doc.selectedBoard)],w,hh,false,x,y);}
 function alpha(x,y,w){return bytes[(y*w+x)*4+3]}
 function point(v,x,y){const b=doc.selectedBoard,p=v.screenAt(b.x+x,b.y+y);busy=true;pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);busy=false;}
 Timer{interval:220;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>550){h.check(false,"timeout "+h.step+" "+doc.notice);return;}
  const v=h.find(work,"soulWorkspaceViewport");if(!v)return;
  if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;h.step++;return;}
  if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(doc.spawnCanvas(600,600,1200,1200,meta,"Large brush")&&layout.togglePaneButton(1,0)&&layout.chooseBrushSize(1000)&&layout.activeStroke.thickness===1000,"real P7 width owner"))return;v.centerSelected();h.step++;return;}
  if(h.step===2){h.point(v,600,600);h.step++;return;}
  if(h.step===3){const l=doc.selectedLayer(doc.selectedBoard);if(!h.check(l.content.length===1&&l.content[0].width===1000,"actual pointer commits 1000 logical px"))return;if(h.sample(80,590,55,20))h.step++;return;}
  if(h.step===4){if(!h.bytes)return;if(!h.check(h.alpha(0,10,55)===0&&h.alpha(35,10,55)>0,"actual 1000px pen reaches logical x115 but not x80"))return;
   if(!h.check(doc.addLayer()&&layout.chooseBrushSize(1.5)&&layout.activeStroke.thickness===1.5,"actual fractional owner"))return;if(!h.check(doc.beginStroke(20.5,20.5,"#ff0000",layout.activeStroke.thickness,100,"pen")&&doc.commitStroke(),"fractional mark commit"))return;h.step++;return;}
  if(h.step===5){if(!h.check(doc.selectedLayer(doc.selectedBoard).content[0].width===1.5&&h.sample(17,17,8,8),"fractional persisted mark"))return;h.step++;return;}
  if(h.step===6){if(!h.bytes)return;const n=h.bytes.filter((a,i)=>i%4===3&&a>0).length;if(!h.check(n>0&&n<16,"fractional actual logical raster "+n))return;
   if(!h.check(layout.togglePixelBrush()&&!layout.chooseBrushSize(1.5)&&!layout.chooseBrushSize(1000)&&layout.chooseBrushSize(3)&&!doc.beginStroke(10,10,"#ff0000",1.5,100,"pixel"),"Pixel remains exact integer 1..3"))return;
   if(!h.check(doc.addRasterLayer()&&doc.beginStroke(600,600,"#ff0000",1000,100,"pen")&&doc.commitStroke(),"actual large raster mark"))return;h.step++;return;}
  if(h.step===7){if(doc.pendingRaster||v.rasterJob)return;const l=doc.selectedLayer(doc.selectedBoard);if(!h.check(l.content.length>0&&h.sample(590,590,20,20),"large raster finalized"))return;h.step++;return;}
  if(h.step===8){if(!h.bytes)return;if(!h.check(h.alpha(10,10,20)===255&&doc.beginStroke(600,600,"#000000",1000,100,"eraser")&&doc.commitStroke(),"large raster full erase"))return;h.step++;return;}
  if(h.step===9){if(doc.pendingRaster||v.rasterJob)return;if(h.sample(590,590,20,20))h.step++;return;}
  if(h.step===10){if(!h.bytes)return;if(!h.check(h.bytes.every((a,i)=>i%4!==3||a===0),"large raster eraser exact zero alpha"))return;console.info("SOUL_BRUSH_WIDTH_PASS");h.busy=true;Qt.quit();}
 }}
}
