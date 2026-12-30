import QtQuick
import Quickshell
import "widgets"
ShellRoot{
Window{
 id:r;visible:true;width:128;height:128;color:"transparent"
 property int testIndex:0
 property int phase:0
 property int ticks:0
 property bool busy:false
 property var held:null
 property var metrics:[]
 property var tests:[
  {id:"raw",tool:"pen",strength:0,soft:false,width:3},
  {id:"medium",tool:"pen",strength:50,soft:false,width:3},
  {id:"strong",tool:"pen",strength:100,soft:false,width:3},
  {id:"straight",tool:"pen",strength:100,soft:false,width:3,straight:true},
  {id:"pixel",tool:"pixel",strength:100,soft:false,width:1},
  {id:"soft",tool:"brush",strength:0,soft:true,width:15,brush:{hardness:1,density:100}},
  {id:"hard",tool:"brush",strength:0,soft:false,width:15,brush:{hardness:1,density:100}},
  {id:"hard-density",tool:"brush",strength:0,soft:false,width:15,brush:{hardness:1,density:55}},
  {id:"hard-legacy",tool:"brush",strength:0,soft:false,width:15,brush:{hardness:2,density:100}},
  {id:"reverse",tool:"brush",strength:80,soft:false,width:9,brush:{hardness:1,density:100},erase:true}
 ]
 SoulArtboardDraft{id:doc}
 SoulArtworkPaintCanvas{id:ink;anchors.fill:parent;marks:doc.selectedLayer(doc.selectedBoard)?.content??[];preview:doc.pendingStroke?.mark??null}
 function check(ok,why){if(!ok){console.error("STABILIZER_QT_FAIL",testIndex,phase,why,doc.notice);busy=true;Qt.exit(1);}return ok}
 function grab(label,next){busy=true;ink.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+label+".png"),"grab "+label))return;busy=false;phase=next;});}
 function jitter(){return Array.from({length:41},(_,i)=>[10+i*2,50+(i%2?4:-4)]);}
 function deviation(p){return p.slice(1,-1).reduce((n,v)=>n+Math.abs(v[1]-50),0)/(p.length-2);}
 Timer{interval:120;repeat:true;running:true;onTriggered:{
  if(r.busy)return;if(++r.ticks>1000){r.check(false,"timeout");return;}
  const t=r.tests[r.testIndex];
  if(r.phase===0){
   const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
   if(!r.check(doc.spawnCanvas(100,100,128,128,meta,t.id),"actual board"))return;
   if(t.erase&&!r.check(doc.commitRegion(Array.from({length:112},(_,i)=>({x:8,y:8+i,w:112})),{kind:"solid",color:"#ff0000",opacity:100}),"actual reverse base"))return;
   const pts=r.testIndex<=4?r.jitter():[[25.3,50.7],[55.7,50.1],[90.3,50.7]];
   if(!r.check(doc.beginStroke(pts[0][0],pts[0][1],"#ff0000",t.width,100,t.tool,null,null,t.erase===true,t.brush??null,t.straight===true,false,t.strength,t.soft),"actual stroke begin"))return;
   for(const p of pts.slice(1))if(!r.check(doc.appendStroke(p[0],p[1]),"append"))return;
   const m=doc.pendingStroke.mark;
   if(r.testIndex<=2){
    if(!r.check(JSON.stringify(m.points[0])===JSON.stringify(pts[0])&&JSON.stringify(m.points[m.points.length-1])===JSON.stringify(pts[pts.length-1]),"exact start/current endpoint"))return;
    r.metrics=r.metrics.concat([r.deviation(m.points)]);
    if(!r.check(t.strength===0?JSON.stringify(m.points)===JSON.stringify(pts):m.stabilizer===t.strength,"actual stabilizer provenance"))return;
   }
   if(t.straight&&!r.check(m.points.length===2&&m.stabilizer===undefined&&JSON.stringify(m.points[1])===JSON.stringify(pts[pts.length-1]),"Shift straight bypass"))return;
   if(t.tool==="pixel"&&!r.check(m.stabilizer===undefined&&m.softEdge===undefined&&m.antialias===undefined,"Pixel fixed hard/no stabilization"))return;
   if(t.tool==="brush"&&!r.check((t.soft?m.softEdge===undefined:m.softEdge===false)&&(!m.brush||m.brush.hardness===t.brush.hardness),"Soft Edge separate from authored hardness"))return;
   r.held=JSON.stringify(m);r.phase++;return;
  }
  if(r.phase===1&&ink.paintReady){r.grab(t.id+"-held",2);return;}
  if(r.phase===2){if(!r.check(doc.commitStroke()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard).content[doc.selectedLayer(doc.selectedBoard).content.length-1])===r.held,"no release path change"))return;r.phase++;return;}
  if(r.phase===3&&ink.paintReady){r.grab(t.id+"-commit",4);return;}
  if(r.phase===4){r.testIndex++;r.phase=0;if(r.testIndex>=r.tests.length){
    if(!r.check(r.metrics[0]===4&&r.metrics[1]<2&&r.metrics[2]<.1,"measured actual jitter "+JSON.stringify(r.metrics)))return;
    console.info("STABILIZER_QT_OWNER_RENDER_PASS",JSON.stringify(r.metrics));r.busy=true;Qt.quit();}return;}
 }}
}

}
