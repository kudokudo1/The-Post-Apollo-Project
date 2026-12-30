import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
import "widgets/CreationStationScrollbarPolicy.js" as Policy
ShellRoot {
 id:h
 property var settings:({})
 property int index:0
 property int step:0
 property bool capturing:false
 property var styles:["bar","circle","ellipse","radius","chamfer","polygon","star"]
 TestEvent{id:pointer}
 FloatingWindow {
  visible:true;implicitWidth:640;implicitHeight:850
  Rectangle{anchors.fill:parent;color:"#141422"}
  Item{
   id:host;x:12;y:15;width:250;height:650
   Flickable{id:content;anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;contentHeight:2400;contentWidth:width;clip:true
    Rectangle{width:content.width;height:2400;color:"#252525"}
   }
   NeonScrollBar{
    id:bar;flickable:content;geometryHost:host;autoHide:false;customStarContour:true
    handleStyle:Policy.value(h.settings,"handleStyle")
    starHandleSize:30;starAreaWidth:33;barAreaWidth:27;barHandleWidth:24
    barHandleRadius:Policy.value(h.settings,"barHandleRadius")
    handleCornerRadius:Policy.value(h.settings,"handleCornerRadius")
    handleChamfer:Policy.value(h.settings,"handleChamfer")
    handlePolygonSides:Policy.value(h.settings,"handlePolygonSides")
    handleStarPoints:Policy.value(h.settings,"handleStarPoints")
    handleStarInner:Policy.value(h.settings,"handleStarInner")
    handleStarCurved:Policy.value(h.settings,"handleStarCurved")
    handleGlowEnabled:false;handleBorderWidth:1;handleColor:"#ff00ff";handleBorderColor:"#ff00ff"
    minimumHandleHeight:24;maximumBarHandleHeight:50
   }
  }
  CreationStationScrollbarControls{id:controls;x:280;y:15;width:340
    settings:h.settings;paletteDraft:null;specimen:bar
    onParameterRequested:(key,value)=>{if(Policy.valid(key,value)){const copy=Object.assign({},h.settings);copy[key]=value;h.settings=copy;}}
  }
 }
 function find(item,name){
  if(!item)return null;if(item.objectName===name)return item;
  for(const child of item.children||[]){const m=find(child,name);if(m)return m;}return null;
 }
 function require(ok,label){if(!ok){console.error("SCROLL_CONTOUR_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){return item&&pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{
  interval:150;repeat:true;running:true
  onTriggered:{
   if(h.capturing)return;
   if(h.step===0){if(h.click(h.find(controls,"creationStationScrollbarPage_handle")))h.step++;return;}
   if(h.step===1){if(h.index>=h.styles.length){console.info("SCROLL_CONTOUR_NATIVE_PASS all=7 endpoints=7 drag=7 real_shared=1");Qt.quit();return;}
     const name=h.styles[h.index];if(!h.require(h.click(h.find(controls,"creationStationScrollbarChoice_handleStyle_"+name)),"select "+name))return;h.step++;return;}
   const name=h.styles[h.index],handle=bar.handleItem;
   if(h.step===2){if(!h.require(bar.handleStyle===name&&handle.width>0&&handle.height>0,"style "+name))return;
    h.click(bar,bar.width/2,bar.height-1);h.step++;return;}
   if(h.step===3){if(!h.require(Math.abs(content.contentY-bar.contentEnd)<1,"end "+name+" "+content.contentY))return;h.click(bar,bar.width/2,1);h.step++;return;}
   if(h.step===4){if(!h.require(Math.abs(content.contentY-bar.contentStart)<1,"start "+name))return;
    const start=handle.y+handle.height/2;
    pointer.mousePress(bar,bar.width/2,start,Qt.LeftButton,Qt.NoModifier,0);
    pointer.mouseMove(bar,bar.width/2,start+20,0,Qt.LeftButton,Qt.NoModifier);
    pointer.mouseRelease(bar,bar.width/2,start+20,Qt.LeftButton,Qt.NoModifier,0);
    h.step++;return;}
   if(h.step===5){if(!h.require(Math.abs(handle.y-20)<2,"drag "+name+" "+handle.y))return;
    h.capturing=true;handle.grabToImage(img=>{
     if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/scroll-"+name+".png"),"capture "+name))return;
     h.capturing=false;h.index++;h.step=1;
    });}
  }
 }
}
