import QtQuick
import Quickshell
import "widgets"
ShellRoot{
Window{
 id:r;visible:true;width:256;height:256;color:"transparent"
 property int testIndex:0
 property int phase:0
 property int ticks:0
 property bool busy:false
 property real magnification:1
 property var tests:[
  {id:"pen-hard",tool:"pen",aa:false,width:3,kind:"binary"},
  {id:"pen-smooth",tool:"pen",aa:true,width:3,kind:"partial"},
  {id:"pencil-hard",tool:"pencil",aa:false,width:3,kind:"binary"},
  {id:"line-hard",tool:"line",aa:false,width:3,kind:"binary"},
  {id:"brush-hard",tool:"brush",aa:false,width:13,brush:{hardness:4,density:100},kind:"binary"},
  {id:"brush-soft",tool:"brush",aa:false,width:13,brush:{hardness:1,density:55},kind:"partial"},
  {id:"brush-legacy",tool:"brush",aa:false,width:13,kind:"partial"},
  {id:"spray-hard",tool:"spray",aa:false,width:20,kind:"partial"},
  {id:"stamp-ring",tool:"stamp",aa:false,width:20,stamp:{shape:"ring",spacing:100,density:1,scatter:0,rotation:0,jitter:0,followPath:false,inkAlpha:255},kind:"binary"},
  {id:"stamp-star",tool:"stamp",aa:false,width:20,stamp:{shape:"star",spacing:100,density:1,scatter:0,rotation:35,jitter:0,followPath:false,inkAlpha:255},kind:"binary"},
  {id:"eraser-hard",tool:"eraser",aa:false,width:7,kind:"binary"},
  {id:"pixel",tool:"pixel",aa:false,width:1,kind:"binary"}
 ]
 SoulArtboardDraft{id:doc}
 SoulArtworkPaintCanvas{id:ink;width:128*r.magnification;height:128*r.magnification;scale:r.magnification;marks:doc.selectedLayer(doc.selectedBoard)?.content??[];preview:doc.pendingStroke?.mark??null}
 function check(ok,why){if(!ok){console.error("AA_QT_FAIL",testIndex,phase,why,doc.notice);busy=true;Qt.exit(1);}return ok}
 function grab(label,next){busy=true;ink.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+label+".png"),"grab "+label))return;busy=false;phase=next;});}
 Timer{interval:100;repeat:true;running:true;onTriggered:{
  if(r.busy)return;if(++r.ticks>1000){r.check(false,"timeout");return;}
  const t=r.tests[r.testIndex];
  if(r.phase===0){
    const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
    if(!r.check(doc.spawnCanvas(100,100,128,128,meta,t.id),"create test board"))return;
    if(t.tool==="eraser"&&!r.check(doc.commitRegion(Array.from({length:96},(_,i)=>({x:16,y:16+i,w:96})),{kind:"solid",color:"#ff0000",opacity:100}),"actual solid erase base"))return;
    if(!r.check(doc.beginStroke(24.3,33.6,"#ff0000",t.width,100,t.tool,null,t.stamp??null,false,t.brush??null,false,t.aa)&&doc.appendStroke(70.7,73.2),"actual stroke begin/append"))return;
    if(!r.check(t.aa||t.tool==="pixel"?doc.pendingStroke.mark.antialias===undefined:doc.pendingStroke.mark.antialias===false,"exact recipe flag"))return;r.phase++;return;}
  if(r.phase===1&&ink.paintReady){r.grab(t.id+"-held",2);return;}
  if(r.phase===2){if(!r.check(doc.commitStroke(),"actual stroke commit"))return;r.phase++;return;}
  if(r.phase===3&&ink.paintReady){r.grab(t.id+"-commit",4);return;}
  if(r.phase===4){if(t.aa){r.phase=7;return;}r.magnification=2;r.phase++;return;}
  if(r.phase===5&&ink.paintReady){r.grab(t.id+"-zoom",6);return;}
  if(r.phase===6){r.magnification=1;r.phase++;return;}
  if(r.phase===7){r.testIndex++;r.phase=0;if(r.testIndex>=r.tests.length){console.info("AA_QT_OWNER_RENDER_PASS");r.busy=true;Qt.quit();}return;}
 }}
}

}
