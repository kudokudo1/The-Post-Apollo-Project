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
 property bool busy:false
 property real measuredDegrees:0
 TestEvent{id:pointer}
 TestCase{id:mouse;when:false}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
    implicitWidth:70;implicitHeight:70;color:"transparent"
    SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n);}
 function check(ok,label){if(!ok){console.error("SOUL_MEASURE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function at(view,b,x,y){return b.mapToItem(view,x,y);}
 function point(view,b,x,y){const p=at(view,b,x,y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function drag(view,b,x,y,xx,yy){const p=at(view,b,x,y),q=at(view,b,xx,yy);mouse.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);mouse.mouseMove(view,(p.x+q.x)/2,(p.y+q.y)/2,20,Qt.LeftButton);mouse.mouseMove(view,q.x,q.y,20,Qt.LeftButton);mouse.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>120){h.check(false,"timeout "+h.step);return;}
    if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
    const a=window.artboardDraft,d=window.layoutDraft,m=d.measurementDraft,view=h.get("soulWorkspaceViewport"),board=h.get("soulWorkspaceSquare"),art=h.get("soulSceneArtworkComposite_"+a.selectedId);
    if(!view||!board||!art)return;
    if(h.step===1){a.resizeSelected(200);a.setGuideOpacity(0);d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,250);view.centerSelected();h.step++;return;}
    if(h.step===2){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_5"))&&view.protractorActive&&h.get("soulProtractorStep").text==="Pick vertex","actual Protractor and P2 contextual controls"))return;h.point(view,board,50,50);h.step++;return;}
    if(h.step===3){if(!h.check(m.record(a.selectedId,"protractor")?.length===1,"vertex"))return;h.point(view,board,100,50);h.step++;return;}
    if(h.step===4){if(!h.check(m.record(a.selectedId,"protractor")?.length===2,"first ray"))return;h.point(view,board,50,100);h.step++;return;}
    if(h.step===5){h.measuredDegrees=m.angleBetween(m.record(a.selectedId,"protractor"));if(!h.check(m.angleBetween([[0,0],[100,0],[0,100]])===90&&Math.abs(h.measuredDegrees-90)<2&&h.get("soulProtractorDegrees").text===h.measuredDegrees.toFixed(2)+"°"&&a.selectedLayer(a.selectedBoard).content.length===0,"90 degree mark-free measurement "+JSON.stringify([m.record(a.selectedId,"protractor"),m.angleBetween(m.record(a.selectedId,"protractor")),h.get("soulProtractorDegrees").text,a.selectedLayer(a.selectedBoard).content.length])))return;h.capture(h.get("soulMeasurementOverlay"),"soul-protractor-overlay",6);return;}
    if(h.step===6){h.capture(art,"soul-protractor-artwork-empty",7);return;}
    if(h.step===7){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_6"))&&view.angleActive,"actual Angle Selector"))return;h.step=70;return;}
    if(h.step===70){const button=h.get("soulAngleSnapNext"),vp=h.get("soulToolGroupViewport");if(!button||!vp)return;const p=button.mapToItem(vp,0,0);if(p.y+button.height>vp.height)vp.contentY=Math.min(vp.contentHeight-vp.height,vp.contentY+p.y+button.height-vp.height);if(!h.check(h.click(button)&&m.snapStep===5,"native snap increment "+JSON.stringify([p,button.width,button.height,vp.height,m.snapStep])))return;h.step=8;return;}
    if(h.step===8){if(!h.check(h.click(h.get("soulAngleSnapNext"))&&m.snapStep===15,"actual 15 degree snap"))return;h.drag(view,board,60,60,110,110);h.step++;return;}
    if(h.step===9){if(!h.check(m.selectedAngle===315&&h.get("soulAngleReadback").text==="315°"&&m.record(a.selectedId,"angle")?.length===2&&a.selectedLayer(a.selectedBoard).content.length===0,"actual 315 degree direction, still no artwork"))return;h.capture(h.get("soulWidgetFrame"),"soul-angle-selector-ui",10);return;}
    if(h.step===10){if(!h.check(h.click(h.get("soulAngleLock"))&&m.angleLock&&h.click(h.get("soulPaneOneSection_4_button_2"))&&view.drawingTool==="line"&&h.get("soulFigureAngleLock").selected,"explicit shared Figure angle lock"))return;h.drag(view,board,30,120,130,145);h.step++;return;}
    if(h.step===11){const mark=a.selectedLayer(a.selectedBoard).content[0];if(!h.check(mark?.tool==="line"&&mark.points.length===2&&Math.abs((mark.points[1][0]-mark.points[0][0])-(mark.points[1][1]-mark.points[0][1]))<.02&&mark.points[1][0]>mark.points[0][0]+30,"real constrained line geometry"))return;h.capture(art,"soul-angle-locked-artwork",12);return;}
    if(h.step===12){if(!h.check(h.click(h.get("soulFigureAngleLock"))&&!m.angleLock&&h.click(h.get("soulPaneOneSection_4_button_5")),"explicit unlock and return to Protractor"))return;h.step=13;return;}
    if(h.step===13){const clear=h.get("soulMeasurementClear"),vp=h.get("soulToolGroupViewport"),p=clear.mapToItem(vp,0,0);if(!h.check(h.get("soulProtractorDegrees").text===h.measuredDegrees.toFixed(2)+"°","preserved independent measurement"))return;if(p.y+clear.height>vp.height)vp.contentY=Math.min(vp.contentHeight-vp.height,vp.contentY+p.y+clear.height-vp.height);if(!h.check(h.click(clear)&&!m.record(a.selectedId,"protractor"),"actual Clear "+JSON.stringify([p,vp.height,clear.width,clear.height,m.record(a.selectedId,"protractor")])))return;console.warn("SOUL_MEASURE_PASS");Qt.quit();}
 }}
}
