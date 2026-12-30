import QtQuick
import Quickshell
import "widgets"
import "widgets/SoulRasterMarkPolicy.js" as RasterMark
import "widgets/SoulCoverageLayerPolicy.js" as Coverage
import "widgets/SoulProtectAlphaPolicy.js" as Alpha
ShellRoot{
 id:r
 property int index:0
 property int phase:0
 property int ticks:0
 property bool busy:false
 property real zoom:1
 property var held:null
 property var transaction:null
 property var tests:[
  {id:"pen-hard",tool:"pen",soft:false,width:15},
  {id:"pen-soft",tool:"pen",soft:true,width:15},
  {id:"pencil-hard",tool:"pencil",soft:false,width:15},
  {id:"pencil-soft",tool:"pencil",soft:true,width:15},
  {id:"eraser-hard",tool:"eraser",soft:false,width:15,base:true},
  {id:"eraser-soft",tool:"eraser",soft:true,width:15,base:true},
  {id:"raster-eraser-soft",tool:"eraser",soft:true,width:15,base:true,raster:true},
  {id:"pixel-hard",tool:"pixel",soft:false,width:1},
  {id:"pixel-soft",tool:"pixel",soft:true,width:1},
  {id:"pixel-raster-soft",tool:"pixel",soft:true,width:3,raster:true},
  {id:"pixel-reverse",tool:"pixel",soft:true,width:1,base:true,erase:true},
  {id:"pixel-onebit",tool:"pixel",soft:true,width:1,onebit:true}
 ]
 SoulArtboardDraft{id:doc;onRasterMarkRequested:receipt=>r.beginRaster(receipt)}
 Window{
    visible:true;width:256;height:256;color:"transparent"
    SoulArtworkPaintCanvas{
      id:ink;width:128*r.zoom;height:128*r.zoom;scale:r.zoom;marks:doc.selectedLayer(doc.selectedBoard)?.content??[];preview:doc.pendingStroke?.mark??null
      coverageType:doc.selectedLayer(doc.selectedBoard)?.storageType??"";coverageTint:doc.selectedLayer(doc.selectedBoard)?.coverageTint??"#000000"
    }
    SoulArtworkSampler{id:sampler;onCompleted:(token,rgba,w,h)=>r.acceptRaster(rgba,w,h);onRefused:(token,why)=>r.check(false,why)}
 }
 function check(ok,why){if(!ok){console.error("SOUL_EXPANDED_SOFT_FAIL",index,phase,why,doc.notice);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok}
 // Exercise the exact ordinary 1-tile Raster request, native artwork sampler,
 // diff and existing atomic owner commit, with synthetic board-only data.
 function beginRaster(receipt){
    const b=doc.selectedBoard,l=doc.selectedLayer(b),t=receipt.bounds;
    if(!check(doc.rasterSourceValid(receipt)&&t.width<=512&&t.height<=512&&!sampler.busy,"one bounded actual Raster receipt"))return;
    const raw=Object.assign({},l,{visible:true,opacity:100,blendMode:"normal",folderId:""});
    transaction={receipt:receipt,board:b,raw:raw,modified:Object.assign({},raw,{content:raw.content.concat([receipt.mark])}),before:null};
    check(sampler.start(index*10,b,[raw],t.width,t.height,false,t.x,t.y,l.storageType==="halftone"),"actual before tile");
 }
 function acceptRaster(rgba,w,h){
    const j=transaction;if(!check(!!j&&doc.rasterSourceValid(j.receipt),"actual unchanged Raster source"))return;
    const t=j.receipt.bounds;
    if(!j.before){j.before=rgba;check(sampler.start(index*10+1,j.board,[j.modified],w,h,false,t.x,t.y,j.raw.storageType==="halftone"),"actual after tile");return;}
    const receipt=j.receipt,type=j.raw.storageType,exact=receipt.mark.protectAlpha?Alpha.exactAlpha(j.before,rgba):rgba;
    const result=RasterMark.diff(Coverage.normalizePixels(j.before,type),Coverage.normalizePixels(exact,type),w,h,t.x,t.y,receipt.width,receipt.height,receipt.selectionRuns);
    transaction=null;if(!check(result.ok,result.reason))return;check(doc.finishRasterMark(receipt,result.marks),"actual atomic Raster edit");
 }
 function rect(x,y,w,h){return Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w}));}
 function grab(name,next){busy=true;ink.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual image"))return;busy=false;phase=next;});}
 Timer{interval:150;repeat:true;running:true;onTriggered:{
  if(r.busy)return;if(++r.ticks>1200){r.check(false,"timeout");return;}
  const t=r.tests[r.index];
  if(r.phase===0){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
    if(!r.check(doc.spawnCanvas(100,100,128,128,meta,t.id),"actual board"))return;
    if(t.raster&&!r.check(doc.addRasterLayer(),"actual Raster layer"))return;
    if(t.onebit&&!r.check(doc.addCoverageLayer(1),"actual binary layer"))return;
    if(t.base&&!r.check(doc.commitRegion(r.rect(8,8,112,112),{kind:"solid",color:"#ff0000",opacity:100}),"actual erase base"))return;
    r.phase++;return;}
  if(r.phase===1){if(doc.pendingRaster||r.transaction||sampler.busy)return;
    const pts=t.tool==="pixel"?[[50.5,50.5]]:[[24.3,50.5],[90.6,50.5]];
    const color=t.onebit?"#000000":"#ff0000";
    if(!r.check(doc.beginStroke(pts[0][0],pts[0][1],color,t.width,100,t.tool,null,null,t.erase===true,null,false,false,0,t.soft),"actual stroke begin"))return;
    for(const p of pts.slice(1))if(!r.check(doc.appendStroke(p[0],p[1]),"actual stroke append"))return;
    const m=doc.pendingStroke.mark;
    if(!r.check(t.onebit||!t.soft?m.softEdge===undefined:m.softEdge===true,"actual canonical soft recipe"))return;
    if(t.raster&&t.tool==="eraser"&&!r.check(m.gridEraser===true,"actual exact logical Raster eraser"))return;
    r.held=JSON.stringify(m);r.phase++;return;}
  if(r.phase===2&&ink.paintReady){r.grab(t.id+"-held",3);return;}
  if(r.phase===3){if(!r.check(doc.commitStroke(),"actual release"))return;r.phase++;return;}
  if(r.phase===4){if(doc.pendingRaster||r.transaction||sampler.busy||!ink.paintReady)return;
    const l=doc.selectedLayer(doc.selectedBoard);
    if(t.raster||t.onebit){if(!r.check(l.content.every(m=>["raster-patch","raster-cut","raster-keep"].includes(m.kind)),"actual baked pixels"))return;}
    else if(!r.check(JSON.stringify(l.content[l.content.length-1])===r.held,"exact held/commit stroke recipe"))return;
    r.grab(t.id+"-commit",5);return;}
  if(r.phase===5){r.zoom=2;r.phase++;return;}
  if(r.phase===6&&ink.paintReady){r.grab(t.id+"-zoom",7);return;}
  if(r.phase===7){r.zoom=1;r.index++;r.phase=0;if(r.index>=r.tests.length){console.info("SOUL_EXPANDED_SOFT_NATIVE_PASS");r.busy=true;Qt.quit();}return;}
 }}
}
