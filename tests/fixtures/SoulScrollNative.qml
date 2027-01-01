import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool waiting:false
 property real priorX:0
 property real priorY:0
 property real priorZoom:1
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 // A bounded viewport is intentional for this scroll stress test. Set the
 // host geometry before the workspace initializes; changing it just before
 // open would preserve the existing pan rather than test initial centering.
 SoulW{id:window;screen:Quickshell.screens[0];frameColor:dock.frameColor;implicitWidth:580;implicitHeight:420}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function require(ok,label){if(!ok){console.error("SOUL_SCROLL_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item,x,y){
   if(!item)return false;
   const view=find(window.contentItem,"soulLayoutEditorViewport");
   if(view&&(item.objectName.startsWith("soulLayout")||item.objectName.startsWith("soulScrollbarMode")))view.reveal(item);
   return pointer.mouseClick(item,x??item.width/2,y??item.height/2,Qt.LeftButton,Qt.NoModifier,0);
 }
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 function pan(view,axis){
    const board=window.artboardDraft.selectedBoard;
    const candidates=[[.15,.2],[.8,.2],[.15,.8],[.8,.8]];
    let x=view.width*.15,y=view.height*.2;
    for(const p of candidates){const q=view.logicalAt(view.width*p[0],view.height*p[1]);if(!board||q.x<board.x||q.x>board.x+(board.width??board.size)||q.y<board.y||q.y>board.y+(board.height??board.size)){x=view.width*p[0];y=view.height*p[1];break;}}
    const current=axis==="vertical"?view.contentY:view.contentX,delta=current>40?55:-55;
    const dx=axis==="horizontal"?delta:0,dy=axis==="vertical"?delta:0;
    pointer.mousePress(view,x,y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,x+dx*.45,y+dy*.45,0,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(view,x+dx,y+dy,0,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);
 }
 function drag(bar,dx,dy){const handle=bar.handleItem,px=handle.x+handle.width/2,py=handle.y+handle.height/2;
   pointer.mousePress(bar,px,py,Qt.LeftButton,Qt.NoModifier,0);
   pointer.mouseMove(bar,px+dx*.4,py+dy*.4,30,Qt.LeftButton,Qt.NoModifier);
   pointer.mouseMove(bar,px+dx,py+dy,60,Qt.LeftButton,Qt.NoModifier);
   pointer.mouseRelease(bar,px+dx,py+dy,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{
  interval:250;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>200){h.require(false,"timeout "+h.step);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   const get=n=>h.find(window.contentItem,n);
   const work=get("soulWorkspace"),d=window.layoutDraft;
   if(h.step===0){h.capture(dock,"soul-diagonal-dock");return;}
   if(h.step===1){if(h.click(dock.buttonItem))h.step++;return;}
   if(!work)return;
   const central=get("soulCentralWorkspace"),area=get("soulWorkspaceViewportArea"),view=get("soulWorkspaceViewport"),v=get("soulWorkspaceVerticalBar"),b=get("soulWorkspaceHorizontalBar");
   if(h.step===2){
    if(!h.require(v.visible&&b.visible&&v.scrollable&&b.scrollable&&v.flickable===view&&b.flickable===view
      &&v.starStyle&&b.starStyle&&v.customStarContour&&b.customStarContour&&v.handleStarPoints===4&&b.handleStarPoints===4&&v.handleStarCurved&&b.handleStarCurved&&v.handleItem.width===14&&v.handleItem.height===14&&b.handleItem.width===14&&b.handleItem.height===14
      &&v.visibilityMode==="persistent"&&b.visibilityMode==="persistent"&&v.x>=area.x+area.width&&b.y>=area.y+area.height&&v.y+v.height<=b.y
      &&view.contentWidth===960&&view.contentHeight===720&&get("soulWorkspaceSquare").width===120&&Math.abs(get("soulWorkspaceSquare").mapToItem(view,60,60).x-view.width/2)<2&&Math.abs(get("soulWorkspaceSquare").mapToItem(view,60,60).y-view.height/2)<2&&get("soulRailTool_settings").labelText==="⚙"&&!get("soulSettingsRecoveryButton"),"default actual bars, gutter, bounded workspace, gear on top "+JSON.stringify({
      visible:[v.visible,b.visible],scrollable:[v.scrollable,b.scrollable],mode:[v.visibilityMode,b.visibilityMode],
      box:[view.width,view.height,view.contentWidth,view.contentHeight,view.contentX,view.contentY],
      gutter:[v.x,area.x+area.width,b.y,area.y+area.height,v.y+v.height],
      center:[get("soulWorkspaceSquare").mapToItem(view,60,60).x,get("soulWorkspaceSquare").mapToItem(view,60,60).y],
      gear:get("soulRailTool_settings").labelText,recovery:!!get("soulSettingsRecoveryButton")})))return;
    h.capture(get("soulWidgetFrame"),"soul-diagonal-workspace");return;
   }
   if(h.step===3){if(h.require(h.click(v,v.width/2,v.height-1)&&h.click(b,b.width-1,b.height/2),"actual end track pointers"))h.step++;return;}
   if(h.step===4){if(!h.require(Math.abs(view.contentY-v.contentEnd)<1&&Math.abs(view.contentX-b.contentEnd)<1,"both endpoints"))return;h.click(v,v.width/2,1);h.click(b,1,b.height/2);h.step++;return;}
   if(h.step===5){if(!h.require(view.contentX===0&&view.contentY===0,"both start endpoints"))return;h.drag(v,0,20);h.step=51;return;}
   if(h.step===51){if(!h.require(view.contentY>0&&Math.abs(v.handleItem.y-20)<2,"actual native vertical drag"))return;h.drag(b,20,0);h.step=6;return;}
   if(h.step===6){if(!h.require(view.contentX>0&&view.contentY>0&&Math.abs(v.handleItem.y-20)<2&&Math.abs(b.handleItem.x-20)<2,"actual two independent drags"))return;
      h.priorX=view.contentX;h.priorY=view.contentY;pointer.mouseMove(v,v.width/2,v.height/2,0,Qt.NoButton,Qt.NoModifier);pointer.mouseWheel(v,v.width/2,v.height/2,Qt.NoButton,Qt.NoModifier,0,-120,80);pointer.mouseMove(b,b.width/2,b.height/2,0,Qt.NoButton,Qt.NoModifier);pointer.mouseWheel(b,b.width/2,b.height/2,Qt.NoButton,Qt.NoModifier,-120,0,80);h.step++;return;}
   if(h.step===7){if(!h.require(view.contentX>h.priorX&&view.contentY>h.priorY,"actual wheel on both axes "+view.contentX+","+view.contentY+" before "+h.priorX+","+h.priorY))return;
      h.priorX=view.contentX;h.priorY=view.contentY;if(h.click(get("soulRailTool_settings")))h.step++;return;}
   if(h.step===8){const settings=get("soulLayoutEditor");
      if(!h.require(window.settingsOpen&&settings&&v.flickable===view&&b.flickable===view&&v.scrollable&&b.scrollable&&v.starStyle&&b.starStyle&&get("soulSettingsInternalBar")?.flickable===settings.scrollTarget&&get("soulSettingsInternalBar").scrollable,"settings owns its actual internal scroll viewport; workspace stays camera-only"))return;
      if(h.click(get("soulScrollbarMode_vertical_fade")))h.step++;return;}
   if(h.step===9){if(!h.require(d.scrollbarMode("vertical")==="fade"&&d.scrollbarMode("horizontal")==="always","independent vertical fade"))return;
      if(h.click(get("soulLayoutSelectRail_upper-1")))h.step++;return;}
   if(h.step===10){if(h.click(get("soulLayoutVisibility")))h.step++;return;}
   if(h.step===11){
      if(!h.require(!d.visibleRail("upper-1")&&get("soulSettingsRecoveryButton")?.visible,"hidden top gear leaves actual recovery"))return;
      h.capture(get("soulWidgetFrame"),"soul-settings");return;}
   if(h.step===12){if(h.click(get("soulSettingsRecoveryButton")))h.step++;return;}
   if(h.step===13){if(!h.require(!window.settingsOpen&&v.flickable===view&&b.flickable===view&&Math.abs(view.contentX-h.priorX)<1&&Math.abs(view.contentY-h.priorY)<1,"settings closes, workspace pan retained"))return;
      pointer.mouseMove(get("managedHeaderClose"),10,10,0,Qt.NoButton,Qt.NoModifier);h.step++;return;}
   if(h.step>=14&&h.step<=18){h.step++;return;}
   if(h.step===19){if(!h.require(!v.visible&&b.visible,"actual fade disappearance and always horizontal"))return;
      h.priorY=view.contentY;h.priorZoom=view.zoom;h.pan(view,"vertical");h.step++;return;}
   if(h.step===20){if(!h.require(v.visible&&Math.abs(view.contentY-h.priorY)>1&&view.zoom===h.priorZoom,"actual native vertical pan reveals bar, no wheel zoom"))return;view.cancelFlick();
      if(h.click(get("soulSettingsRecoveryButton")))h.step++;return;}
   if(h.step===21){if(!h.require(window.settingsOpen,"recovery reopens same settings")||!h.click(get("soulScrollbarMode_vertical_always")))return;h.step++;return;}
   if(h.step===22){if(h.click(get("soulScrollbarMode_horizontal_fade")))h.step++;return;}
   if(h.step===23){if(!h.require(d.scrollbarMode("horizontal")==="fade"&&d.scrollbarMode("vertical")==="always","independent horizontal fade"))return;
      if(h.click(get("soulLayoutSelectRail_upper-1"))&&h.click(get("soulLayoutVisibility")))h.step++;return;}
   if(h.step===24){if(!h.require(d.visibleRail("upper-1")&&!get("soulSettingsRecoveryButton")&&h.click(get("soulRailTool_settings")),"top gear restored, recovery hidden"))return;h.step++;return;}
   if(h.step===25){if(!h.require(!window.settingsOpen&&v.visible,"always vertical restored"))return;view.cancelFlick();get("managedHeaderClose").forceActiveFocus();pointer.mouseMove(b,b.width/2,b.height/2,0,Qt.NoButton,Qt.NoModifier);pointer.mouseMove(view,view.width*.25,view.height*.25,0,Qt.NoButton,Qt.NoModifier);pointer.mouseMove(get("managedHeaderClose"),10,10,0,Qt.NoButton,Qt.NoModifier);h.step++;return;}
   if(h.step>=26&&h.step<=35){h.step++;return;}
   if(h.step===36){if(!h.require(!b.visible&&v.visible,"actual horizontal fades independently"))return;h.priorX=view.contentX;h.priorZoom=view.zoom;h.pan(view,"horizontal");h.step++;return;}
   if(h.step===37){if(!h.require(b.visible&&Math.abs(view.contentX-h.priorX)>1&&view.zoom===h.priorZoom,"native horizontal pan reveals bar, zoom unchanged"))return;d.setScrollbarMode("horizontal","always");const a=window.artboardDraft;a.setDocumentExtent("width",8000);a.setDocumentExtent("height",8000);view.zoomCenter(.5);window.requestSizeTick(100);h.step++;return;}
   if(h.step===38){if(!h.require(window.fullscreen&&v.starStyle&&b.starStyle&&v.scrollable&&b.scrollable&&v.handleItem.width===14&&b.handleItem.height===14,"full native fixed star after zoom and expanded document"))return;h.click(v,v.width/2,v.height-1);h.click(b,b.width-1,b.height/2);h.step++;return;}
   if(h.step===39){if(!h.require(Math.abs(view.contentX-b.contentEnd)<1&&Math.abs(view.contentY-v.contentEnd)<1,"full endpoints after zoom"))return;window.requestSizeTick(0);h.step++;return;}
   if(h.step===40){if(!h.require(window.sizeTick===0&&v.starStyle&&b.starStyle&&v.trackLength>=22&&b.trackLength>=22&&v.handleItem.width===14&&b.handleItem.height===14,"compact native fixed star and travel"))return;h.click(v,v.width/2,1);h.click(b,1,b.height/2);h.step++;return;}
   if(h.step===41){if(!h.require(view.contentX===0&&view.contentY===0,"compact endpoints after changing range"))return;h.capture(get("soulWidgetFrame"),"soul-scroll-compact-stars");return;}
   if(h.step===42){console.info("SOUL_SCROLL_NATIVE_PASS endpoints=6 drag=2 wheel=2 switch=1 retained_pan=1 fade=2 empty_pan=2 gear=1 recovery=1 independent=1 curved_stars=2 full_compact=2");Qt.quit();}
  }
 }
}
