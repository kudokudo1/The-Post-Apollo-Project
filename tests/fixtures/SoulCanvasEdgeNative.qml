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
 [1.001,20.37,30.63,120,92,null],
 [.137,1.43,2.69,113,81,null],
 [2.37,30.61,40.23,83,62,"#dadada"],
 [1.333,-20.38,30.29,120,85,null],
 [1.111,200.51,140.61,170,130,"#102030"],
 [8.1,20.23,30.91,60,40,null],
 [1.1,0.15,0.23,150,100,null]
 ]
 SoulArtboardDraft{id:d;documentWidth:2000;documentHeight:2000}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:320;implicitHeight:240;color:"#14101f"
  SoulArtboardViewport{id:v;anchors.fill:parent;doc:d}
 }
 Timer{interval:300;repeat:true;running:true;onTriggered:{
   if(h.busy)return;
   if(h.step>=h.cases.length){console.warn("SOUL_EDGE_PASS");Qt.quit();return;}
   const c=h.cases[h.step];
   if(!h.prepared){
    d.zoom=c[0];
    d.boards=({"square-1":{id:"square-1",x:500,y:500,width:c[3],height:c[4],metadata:{paperColor:c[5]}}});
    v.setPan(500-c[1]/d.zoom,500-c[2]/d.zoom);
    h.prepared=true;return;
   }
   const b=v.doc.selectedBoard;
   const l=v.originScreenX+b.x*d.zoom-v.contentX,t=v.originScreenY+b.y*d.zoom-v.contentY;
   console.warn("SOUL_EDGE_CASE",h.step,l,t,l+b.width*d.zoom,t+b.height*d.zoom,v.width,v.height);
   h.busy=true;
   v.grabToImage(result=>{result.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/edge-"+h.step+".png");h.step++;h.busy=false;h.prepared=false;});
 }}
}
