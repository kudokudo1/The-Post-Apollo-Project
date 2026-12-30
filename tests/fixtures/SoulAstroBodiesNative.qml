import QtQuick
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulTransparencyPaint.js" as Guide
ShellRoot{
 id:h
 property int ticks:0
 property int step:0
 property var spec:({mode:"fixed",lat:0,lon:0,utc:"2026-12-30T12:00:00"})
 SoulArtboardDraft{id:d;documentWidth:2000;documentHeight:2000}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:1000;implicitHeight:430;color:"#14101f"
  SoulArtboardViewport{id:v;width:310;height:310;doc:d}
  SoulCanvasDraftPreview{id:p;x:330;width:310;pixelWidth:300;pixelHeight:300;seed:1;paperEnabled:false;paperColor:"white";coverage:40;guide:h.spec.mode==="random"?null:h.spec}
  SoulWorkspaceSky{id:w;x:660;width:310;height:310;backgroundSpec:h.spec;camera:({x:0,y:0,ox:0,oy:0,zoom:1});renderLeft:0;renderTop:0;documentWidth:300;documentHeight:300;board:null;boardWidth:0;boardHeight:0}
 }
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function check(ok,msg){if(!ok){console.error("SOUL_ASTRO_BODIES_FAIL",msg);Qt.callLater(()=>Qt.exit(1));}return ok;}
 Timer{interval:300;running:true;repeat:true;onTriggered:{
  if(++h.ticks>100){h.check(false,"timeout "+h.step);return;}
  if(h.step===0){
   d.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};
   if(!h.check(d.setSkyGuide("fixed",0,0,h.spec.utc),"set deterministic guide"))return;
   v.centerSelected();
   if(!h.check(Guide.bodySize([0,0,"jupiter","♃",40],1,300)>Guide.bodySize([0,0,"mercury","☿",7],1,300)&&Guide.bodySize([0,0,"jupiter","♃",30],1,300)<Guide.bodySize([0,0,"jupiter","♃",45],1,300),"physical diameter and distance factor"))return;
   h.step++;return;
  }
  const r=h.find(v,"soulAstroGuideReader"),pr=h.find(p,"soulNewCanvasPreviewAstro"),wr=w.reader;
  if(h.step===1){
   if(!r||!pr||!wr||[r,pr,wr].some(q=>q.pending||q.receiptKey!==q.key||!q.bodies.length))return;
   if(!h.check([r,pr,wr].every(q=>q.bodies.some(b=>b[2]==="sun"&&b[3]==="☉")),"each real source received Sun"))return;
   if(!h.check(JSON.stringify(v.guideBodies)===JSON.stringify(r.bodies)&&JSON.stringify(h.find(p,"soulNewCanvasPreviewGuide").bodies)===JSON.stringify(pr.bodies)&&JSON.stringify(h.find(w,"soulWorkspaceSkyPaint").bodies)===JSON.stringify(wr.bodies),"all three native painters consume exact receipt"))return;
   console.info("SOUL_ASTRO_BODIES_POSITIONS",JSON.stringify(wr.bodies));
   h.step++;return;
  }
  if(h.step===2){
   w.grabToImage(img=>{if(!h.check(img.saveToFile((Quickshell.env("PA_MANIFEST_OUT")||Quickshell.env("PA_INPUT_OUT"))+"/astro-bodies.png"),"native image"))return;
       h.spec={mode:"random"};d.setSkyGuide("random");h.step=4;});
   h.step++;return;
  }
  if(h.step===4){if(!h.check(!v.guideBodies.length&&!pr.bodies.length&&(!w.reader||!w.reader.bodies.length),"random releases bodies"))return;console.info("SOUL_ASTRO_BODIES_PASS");Qt.quit();}
 }}
}
