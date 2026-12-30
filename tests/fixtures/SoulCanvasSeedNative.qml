import QtQuick
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property bool busy:false
 property bool prepared:false
 property var cases:[
 [1.0,10.37,10.63,300,220,null],
 [1.0,-30.63,-10.37,300,220,null],
 [1.0,10.37,10.63,300,220,null]
 ]
 SoulArtboardDraft{id:d;documentWidth:2000;documentHeight:2000}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:320;implicitHeight:240;color:"#14101f"
  SoulArtboardViewport{id:v;anchors.fill:parent;doc:d}
 }
 Timer{interval:300;repeat:true;running:true;onTriggered:{
   if(h.busy)return;
   if(h.step>=h.cases.length){const s=d.selectedBoard.skySeed; if(!d.spawn(500,500,120,"New")||d.selectedBoard.skySeed===s||d.exportSnapshot(d.selectedId).skySeed!==d.selectedBoard.skySeed){console.error("SOUL_SEED_FAIL");Qt.exit(1);return;} console.warn("SOUL_SEED_PASS");Qt.quit();return;}
   const c=h.cases[h.step];
   if(!h.prepared){
    d.zoom=c[0];
    d.boards=({"square-1":{id:"square-1",x:500,y:500,width:c[3],height:c[4],guideOpacity:37,metadata:{paperColor:c[5]},skySeed:123456}});
    v.setPan(500-c[1]/d.zoom,500-c[2]/d.zoom);
    h.prepared=true;return;
   }
   const b=v.doc.selectedBoard;
   const l=v.originScreenX+b.x*d.zoom-v.contentX,t=v.originScreenY+b.y*d.zoom-v.contentY;
   console.warn("SOUL_EDGE_CASE",h.step,l,t,l+b.width*d.zoom,t+b.height*d.zoom,v.width,v.height);
   h.busy=true;
   v.grabToImage(result=>{result.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/sky-"+h.step+".png");h.step++;h.busy=false;h.prepared=false;});
 }}
}
