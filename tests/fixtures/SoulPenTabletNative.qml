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
 property string documentBefore:""
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
 implicitWidth:70;implicitHeight:70;color:"transparent";SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function get(n){return find(window.contentItem,n);}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function check(ok,msg){if(!ok){console.error("SOUL_PEN_FAIL",msg);Qt.callLater(()=>Qt.exit(1));}return ok;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(++h.ticks>90){h.check(false,"timeout "+h.step);return;}
   if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
   const v=h.get("soulWorkspaceViewport"),d=window.artboardDraft,l=window.layoutDraft,p=l.penProfile;
   if(!v)return;
   if(h.step===1){const pen=h.get("soulRailTool_pen"),gear=h.get("soulRailTool_settings");if(!h.check(pen&&gear&&pen.mapToItem(gear,0,0).x>=gear.width&&h.click(pen),"real tablet instrument beside settings"))return;h.documentBefore=JSON.stringify(d.boards);h.step++;return;}
   if(h.step===2){const panel=h.get("soulPenPanel"),test=h.get("soulPenTestOverlay");if(!h.check(panel&&panel.visible&&v.visible&&!p.observation&&test&&!test.visible,"front of real viewport, honest no tablet"))return;if(!h.check(h.click(h.get("soulPenPressureToggle"))&&p.pressureEnabled&&h.click(h.get("soulPenTestToggle"))&&p.testMode,"actual profile and pen test controls"))return;h.step++;return;}
   if(h.step===3){const test=h.get("soulPenTestOverlay");const x=test.width*.65,y=test.height*.65;pointer.mousePress(test,x,y,Qt.LeftButton,Qt.NoModifier,20);pointer.mouseMove(test,x+20,y+15,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(test,x+20,y+15,Qt.LeftButton,Qt.NoModifier,20);h.step++;return;}
   if(h.step===4){const test=h.get("soulPenTestOverlay");if(!h.check(test.points.length>=2&&test.testStroke.thickness===l.activeStroke.thickness&&JSON.stringify(d.boards)===h.documentBefore&&!p.observation,"temporary mouse test marks on current canvas, no fake tablet or writes"))return;
     if(!h.check(h.click(h.get("soulPenHotkeys"))&&h.get("soulTabletHotkeysPage").visible&&!h.get("soulHotkeysPage")&&h.click(h.get("soulPenButton_right"))&&p.rightAction==="undo","actual stylus mapping, not general catalog"))return;
     const fake={device:{capabilities:PointerDevice.Pressure},pressure:.25};if(!h.check(p.stroke({thickness:20,opacity:80},fake).thickness===5&&p.stroke({thickness:20,opacity:80},null).thickness===20,"synthetic pressure policy exact; mouse unaffected"))return;
     const a={type:PointerDevice.Stylus,systemId:101,name:"Synthetic pen A",buttonCount:4},b={type:PointerDevice.Stylus,systemId:102,name:"Synthetic pen B",buttonCount:2};
     if(!h.check(p.recordDevice(a,Qt.RightButton)&&p.recordDevice(a,Qt.BackButton)&&p.recordDevice(b,Qt.RightButton)&&!p.recordDevice({type:PointerDevice.Mouse,systemId:100},Qt.RightButton)&&p.devices.length===2,"distinct synthetic tablet identity and actual signal admission"))return;
     h.step++;return;}
   if(h.step===5){const row=h.get("soulObservedPenButton_button-"+Qt.BackButton);if(!row)return;
     if(!h.check(h.click(row)&&p.selectedAction("button-"+Qt.BackButton)==="undo"&&h.click(row)&&p.selectedAction("button-"+Qt.BackButton)==="redo"&&h.click(row)&&p.selectedAction("button-"+Qt.BackButton)==="swap","actual pointer per-device observed button action cycling"))return;
     const a={type:PointerDevice.Stylus,systemId:101,name:"Synthetic pen A",buttonCount:4},b={type:PointerDevice.Stylus,systemId:102,name:"Synthetic pen B",buttonCount:2};
     if(!h.check(p.actionFor(a,Qt.BackButton)==="swap"&&p.actionFor(b,Qt.BackButton)==="none","different devices don't share extra bindings"))return;
     if(!h.check(h.click(h.get("soulPenDevice_1"))&&p.selectedDevice.id===p.deviceId(b)&&p.selectedDevice.buttons.length===1,"actual pointer selects second device"))return;
     if(!h.check(h.click(h.get("soulPenClose")),"actual close"))return;h.step++;return;}
   if(h.step===6){const a={type:PointerDevice.Stylus,systemId:101,name:"Synthetic pen A",buttonCount:4};const prior=l.colorDraft.activeSlot;if(!h.check(v.penAction({device:a},Qt.BackButton)&&l.colorDraft.activeSlot!==prior,"synthetic typed input dispatch to actual Soul color owner"))return;h.step++;return;}
   if(h.step===7){if(!h.check(!p.testMode&&!h.get("soulPenPanel")&&v.visible&&JSON.stringify(d.boards)===h.documentBefore,"close ends test without art mutation"))return;console.info("SOUL_PEN_NATIVE_PASS");Qt.quit();}
 }}
}
