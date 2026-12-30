import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/CreationStationCanvasFormatPolicy.js" as Format
ShellRoot {
 id:h
 TestEvent{id:pointer}
 Window{visible:true;width:1480;height:960
   CreationStationSurface{id:s;x:30;y:40;width:1300;height:800;menuOpen:true}
 }
 property int step:0
 property int ticks:0
 property var before:null
 property bool capturing:false
 function find(o,n){if(!o)return null;if(o.objectName===n)return o;for(const c of o.children||[]){const r=find(c,n);if(r)return r;}return null;}
 function item(n){return find(s,n);}
 function check(ok,label){if(!ok){console.error("CANVAS_TRANSFORM_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(n){const i=item(n);return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function drag(n,dx,dy,mods){
    const i=item(n),e=item("creationStationCanvasTransform");if(!i||!e)return false;
    const p=i.mapToItem(e,i.width/2,i.height/2);
    pointer.mouseMove(e,p.x,p.y,20,Qt.NoButton,Qt.NoModifier);
    pointer.mousePress(e,p.x,p.y,Qt.LeftButton,mods,20);
    pointer.mouseMove(e,p.x+dx,p.y+dy,40,Qt.LeftButton,mods);
    pointer.mouseRelease(e,p.x+dx,p.y+dy,Qt.LeftButton,mods,20);
    return true;
 }
 function near(a,b,eps=1.1){return Math.abs(a-b)<=eps;}
 Timer{repeat:true;running:true;interval:220
 onTriggered:{
  if(++h.ticks>100){h.check(false,"timeout "+h.step);return;}
  const c=s.canvasDraftLoader.item,e=h.item("creationStationCanvasTransform");
  if(!c||h.capturing)return;
  switch(h.step){
  case 0:if(!h.check(h.click("creationStationMode_surface"),"Canvas pointer"))return;h.step++;return;
  case 1:
    if(!e)return;
    h.before=c.baseShape;
    if(!h.check(h.drag("canvasTransformMove_base",22,16,Qt.NoModifier),"move base"))return;
    h.step++;return;
  case 2:
    if(!h.check(c.baseShape.centerX>0&&c.baseShape.centerY>0&&c.baseShape.logicalWidth===h.before.logicalWidth,"base offset exact owner"))return;
    h.before=c.baseShape;
    const scale=e.camera.scale;
    pointer.keyClick(Qt.Key_Equal,Qt.ControlModifier,20);
    if(!h.check(e.camera.scale>scale&&c.baseShape.logicalWidth===h.before.logicalWidth,"Ctrl+= zoom independent of geometry"))return;
    if(!h.check(h.drag("canvasTransformHandle_e",26,0,Qt.NoModifier),"east resize under zoom"))return;
    h.step++;return;
  case 3:
    if(!h.check(c.logicalWidth>h.before.logicalWidth&&h.near(c.centerX-c.logicalWidth/2,h.before.centerX-h.before.logicalWidth/2,.01)&&c.logicalHeight===h.before.logicalHeight,"opposite side anchored"))return;
    const zoomed=e.camera.scale;
    pointer.keyClick(Qt.Key_Minus,Qt.ControlModifier,20);
    if(!h.check(e.camera.scale<zoomed,"Ctrl+- zoom out"))return;
    pointer.keyClick(Qt.Key_0,Qt.ControlModifier,20);
    if(!h.check(h.item("creationStationCanvasPreviewArea").zoomFactor===1,"Ctrl+0 resets frame"))return;
    h.before=c.baseShape;
    if(!h.check(h.drag("canvasTransformHandle_se",24,22,Qt.ShiftModifier),"shift corner"))return;
    h.step++;return;
  case 4:
    if(!h.check(h.near(c.logicalWidth/c.logicalHeight,h.before.logicalWidth/h.before.logicalHeight,.03)&&c.logicalWidth>h.before.logicalWidth&&h.near(c.centerX-c.logicalWidth/2,h.before.centerX-h.before.logicalWidth/2,.01),"aspect + opposite corner"))return;
    h.before=c.baseShape;
    if(!h.check(h.drag("canvasTransformHandle_w",-20,0,Qt.AltModifier),"alt center"))return;
    h.step++;return;
  case 5:
    if(!h.check(c.centerX===h.before.centerX&&c.centerY===h.before.centerY&&c.logicalWidth>h.before.logicalWidth,"alt retains center"))return;
    if(!h.check(c.addPositiveLayer("#55CFCA")&&h.click("creationStationCanvasMode_layers"),"Positive real route"))return;
    h.before=c.selectedPositiveLayer;h.step++;return;
  case 6:
    if(!h.check(h.drag("canvasTransformMove_"+c.selectedPositiveId,20,-12,Qt.NoModifier),"positive move"))return;
    h.step++;return;
  case 7:
    if(!h.check(c.selectedPositiveLayer.centerX>500&&c.selectedPositiveLayer.centerY<500&&c.selectedPositiveLayer.insetX===h.before.insetX,"positive independent position"))return;
    h.before=c.selectedPositiveLayer;
    if(!h.check(h.drag("canvasTransformHandle_e",-15,0,Qt.NoModifier),"positive resize"))return;h.step++;return;
  case 8:
    if(!h.check(c.selectedPositiveLayer.insetX>h.before.insetX&&h.near(c.selectedPositiveLayer.centerX+c.selectedPositiveLayer.insetX,h.before.centerX+h.before.insetX,2),"positive resize real"))return;
    if(!h.check(c.addNegativeHole()&&c.setNegativeParameter("rotation",37)&&h.click("creationStationCanvasMode_holes"),"Negative real route"))return;
    h.before=c.selectedNegativeHole;h.step++;return;
  case 9:
    if(!h.check(h.drag("canvasTransformMove_"+c.selectedNegativeId,-20,18,Qt.NoModifier),"negative move"))return;h.step++;return;
  case 10:
    if(!h.check(c.selectedNegativeHole.centerX<500&&c.selectedNegativeHole.centerY>500&&c.selectedNegativeHole.rotation===37,"negative movement preserves rotation"))return;
    h.before=c.selectedNegativeHole;
    if(!h.check(h.drag("canvasTransformHandle_se",15,18,Qt.NoModifier),"rotated hole resize"))return;h.step++;return;
  case 11:
    if(!h.check(c.selectedNegativeHole.width>h.before.width&&c.selectedNegativeHole.rotation===37&&!!c.currentFormDocument,"rotated resize exact durable document"))return;
    const specimen=h.item("creationStationCanvasSpecimen");if(!specimen.ready)return;
    const hole=c.selectedNegativeHole,positive=c.selectedPositiveLayer;
    console.info("CANVAS_TRANSFORM_RASTER",hole.centerX,hole.centerY,positive.centerX,positive.centerY);
    h.capturing=true;
    if(!h.check(specimen.grabToImage(img=>{
        h.check(img.saveToFile(Quickshell.env("PA_TRANSFORM_OUT")+"/transformed.png"),"actual alpha capture");
        h.capturing=false;h.step++;
    }),"actual alpha capture request"))return;
    return;
  case 12:
    const f=Format.edited(null,{headerPlacement:"top",dividerVisible:true,dividerLength:60,
        verticalDividers:[Object.assign(Format.verticalDefaults("vertical-1"),{position:30,offset:50,dividerLength:50})],
        subheaders:[{id:"subheader-1",title:"DEMO",placement:"bottom",size:12,gap:4,divider:true}]});
    if(!h.check(c.updateSelected({format:f})&&h.click("creationStationCanvasMode_format"),"Format route"))return;h.step++;return;
  case 13:
    if(!h.check(e.kind==="shape"&&e.selectedId==="base"&&!!h.item("canvasTransformHandle_n"),"Format same physical frame transform"))return;
    if(!h.check(h.drag("canvasFormatTransformMove_vertical-1",22,12,Qt.NoModifier),"actual vertical move"))return;h.step++;return;
  case 14:
    const v=c.baseShape.format.verticalDividers[0];
    if(!h.check(v.position>30&&v.offset>50&&h.item("creationStationCanvasVerticalDividerPane").selectedId==="vertical-1","vertical actual controls sync"))return;
    h.before=v;if(!h.check(h.drag("canvasFormatTransformHandle_vertical-1_top",0,-12,Qt.NoModifier),"actual vertical top endpoint"))return;h.step++;return;
  case 15:
    const v2=c.baseShape.format.verticalDividers[0];
    if(!h.check(v2.dividerLength>h.before.dividerLength,"vertical actual length changed"))return;
    if(!h.check(h.click("canvasFormatTransformMove_horizontal")&&h.drag("canvasFormatTransformHandle_horizontal_right",18,0,Qt.NoModifier),"actual horizontal length handle"))return;
    h.step++;return;
  case 16:
    if(!h.check(c.baseShape.format.dividerLength>60,"horizontal documented centered length"))return;
    if(!h.check(h.drag("canvasFormatTransformMove_header",0,160,Qt.NoModifier),"actual header placement drag"))return;h.step++;return;
  case 17:
    if(!h.check(c.baseShape.format.headerPlacement==="bottom","header actual bottom placement"))return;
    if(!h.check(h.drag("canvasFormatTransformMove_subheader-1",0,-130,Qt.NoModifier),"real subheader placement drag"))return;h.step++;return;
  case 18:
    if(!h.check(c.baseShape.format.subheaders[0].placement==="top"&&h.item("creationStationCanvasSubheaderPane").selectedId==="subheader-1","subheader real row and placement"))return;
    if(!h.check(h.drag("canvasFormatTransformHandle_subheader-1_bottom",0,6,Qt.NoModifier),"actual text row size"))return;h.step++;return;
  case 19:
    if(!h.check(c.baseShape.format.subheaders[0].size>12&&!!c.currentFormDocument,"subheader actual durable size"))return;
    console.info("CANVAS_TRANSFORM_NATIVE_PASS shape=1 side=1 aspect=1 center=1 positive=1 negative=1 format_frame=1 vertical=1 horizontal=1 header=1 subheader=1");Qt.quit();return;
  }
 }
 }
}

