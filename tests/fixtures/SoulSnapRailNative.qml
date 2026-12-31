import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property string phase:Quickshell.env("SOUL_SNAP_PHASE")||"write"
 property int step:0
 property int ticks:0
 property bool waiting:false
 property var initial:null
 property real prior:0
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true; WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive; TestEvent{id:keys}}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function get(name){return find(w.contentItem,name);}
 function check(ok,why){if(!ok){console.error("SOUL_SNAP_FAIL",why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function selectMode(d,mode){return h.click(h.get("soulSnapMode_"+mode))&&d.snapGrid.mode===mode&&!d.snapCalibration;}
 function armMode(d,mode){return h.selectMode(d,mode)&&h.click(h.get("soulSnapReservedStar"))&&d.snapCalibration?.mode===mode;}
 function savedModes(d){const all=JSON.parse(JSON.stringify(d.snapGrid));delete all.mode;return JSON.stringify(all);}
 function move(v,x,y){const p=v.screenAt(x,y);return pointer.mouseMove(v,p.x,p.y,20,Qt.NoButton,Qt.NoModifier);}
 function lock(v,x,y){const p=v.screenAt(x,y);return pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function draw(v,x,y,xx,yy){const a=v.screenAt(x,y),b=v.screenAt(xx,yy);pointer.mousePress(v,a.x,a.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,b.x,b.y,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,b.x,b.y,Qt.LeftButton,Qt.NoModifier,0);}
 function marks(a){return a.selectedLayer(a.selectedBoard).content;}
 function last(a){const m=marks(a);return m[m.length-1];}
 function sameCoord(mark,i,value){return mark?.points?.length>=2&&mark.points.every(p=>Math.abs(p[i]-value)<.2);}
 function capture(item,name){waiting=true;item.grabToImage(img=>{img.saveToFile((Quickshell.env("PA_MANIFEST_OUT")||Quickshell.env("PA_INPUT_OUT"))+"/"+name+".png");waiting=false;step++;});}
 Timer{interval:260;running:true;repeat:true;onTriggered:{
  if(h.waiting)return;if(++h.ticks>200){h.check(false,"timeout "+h.step);return;}
  const d=w.layoutDraft,a=w.artboardDraft,v=h.get("soulWorkspaceViewport"),p=w.layoutPreferences,bar=h.get("soulSnapRail");
  if(h.phase==="write"&&h.step===35){if(p.saving)return;if(!h.check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"actual local snap preference saved"))return;console.info("SOUL_SNAP_PASS write");Qt.quit();return;}
  if(!p.loaded||!v||!bar)return;
  if(h.phase==="read"){
      if(!h.check(p.ready&&d.visibleRail("upper-2")&&d.snapRail.history===76&&d.snapRail.aa===135&&d.snapGrid.mode===8&&d.snapGrid.perspective.points.length===4&&Math.abs(d.snapGrid.circle.points[0][0]-.5)<.01&&d.snapGrid.parallel.angle===45&&Math.abs(d.snapGrid.hash.x-.53333)<.01&&Math.abs(d.snapGrid.room.y-.4)<.01&&!d.snapCalibration,"actual cold persisted divider and committed radial, no armed gesture"))return;
      const saved=h.savedModes(d);for(const mode of [2,3,4,5,6,7,9,8,1,8])if(!h.check(h.selectMode(d,mode)&&h.savedModes(d)===saved,"cold actual independent mode selection "+mode))return;
      console.info("SOUL_SNAP_PASS read");Qt.quit();return;
  }
  if(h.step===0){
      if(!h.check(d.visibleRail("upper-2")&&h.get("soulRail_upper-2").visible&&h.get("soulSnapUndo").label==="⮜"&&h.get("soulSnapRedo").label==="⮞"&&[1,2,3,4,5,6,7,8,9,10].every(n=>{const i=h.get("soulSnapMode_"+n);return i&&i.width===i.height})&&h.get("soulSnapMode_1").labelText==="⏻"&&h.get("soulSnapMode_6").interactive===true&&h.get("soulSnapMode_2").x<h.get("soulSnapMode_6").x&&h.get("soulSnapMode_6").x<h.get("soulSnapMode_4").x&&h.get("soulSnapMode_5").x<h.get("soulSnapMode_3").x&&h.get("soulSnapMode_3").x<h.get("soulSnapMode_7").x&&h.get("soulSnapMode_7").x<h.get("soulSnapMode_9").x&&h.get("soulSnapMode_9").x<h.get("soulSnapMode_8").x&&h.get("soulSnapReservedStar")&&h.get("soulSnapGestureDropdown")&&h.get("soulSnapAntialias"),"actual default secondary physical rail, square bank and canonical arrow controls"))return;
      const combo=h.get("soulSnapGestureDropdown");if(!h.check(combo.currentText==="Freehand"&&combo.count===1&&h.click(combo)&&combo.popup.visible,"actual Freehand gesture menu opens"))return;h.step=900;return;
  }
  if(h.step===900){const combo=h.get("soulSnapGestureDropdown"),option=h.find(combo.popup.contentItem,"soulSnapGestureDropdownOption_0");if(!h.check(h.click(option)&&combo.currentText==="Freehand","actual Freehand selected without changing current drawing owner"))return;
      if(!h.check(d.paneOneActiveButton==="1:1","opening Pencil already selected"))return;a.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};v.centerSelected();h.step=1;return;
  }
  if(h.step===1){const aa=h.get("soulSnapAntialias");if(!h.check(aa.supported&&aa.checked&&h.click(aa)&&!aa.checked&&!d.antiAliasFor(d.activeStrokeKey),"native AA checkbox toggles supported Pencil"))return;if(!h.check(h.selectMode(d,2)&&d.snapGrid.parallel.spacing===32&&h.marks(a).length===0&&h.click(h.get("soulSnapReservedStar"))&&d.snapCalibration?.mode===2,"mode selects default guide without calibration; only star arms"))return;h.move(v,740,650);h.step++;return;}
  if(h.step===2){if(!h.check(d.snapCalibration.ready&&d.snapCalibration.value.angle===0&&d.snapCalibration.value.spacing===30&&h.marks(a).length===0&&h.get("soulSnapCalibrationCapture").visible,"live orientation/spacing from native pointer, zero ink"))return;h.capture(h.get("soulWidgetFrame"),"soul-snap-calibrating");return;}
  if(h.step===3){if(!h.check(h.lock(v,740,650)&&!d.snapCalibration&&d.snapGrid.mode===2&&h.marks(a).length===0&&h.get("soulSnapGuide"),"next click locks without drawing"))return;h.draw(v,620,641,700,680);h.step++;return;}
  if(h.step===4){if(!h.check(h.sameCoord(h.last(a),1,141)&&h.last(a).antialias===false,"actual parallel directional Pencil points preserve press y141 with checkbox AA=false"))return;
      const u=h.get("soulSnapUndo");if(!h.check(u.available&&h.click(u)&&h.marks(a).length===0,"real top Undo"))return;h.step++;return;}
  if(h.step===5){const r=h.get("soulSnapRedo");if(!h.check(r.available&&h.click(r)&&h.sameCoord(h.last(a),1,141),"real top Redo exact stroke"))return;
      if(!h.check(h.armMode(d,3),"hash calibration armed"))return;h.move(v,660,660);h.step++;return;}
  if(h.step===6){if(!h.check(d.snapCalibration.ready&&d.snapCalibration.value.spacing===5,"hash live origin/spacing"))return;h.lock(v,660,660);h.draw(v,650,650,655,690);h.step++;return;}
  if(h.step===7){if(!h.check(d.snapGrid.mode===3&&h.marks(a).length===2&&h.sameCoord(h.last(a),0,150),"actual hash vertical line, no calibration stroke"))return;
      if(!h.check(h.armMode(d,4),"radial mode star"))return;h.move(v,650,650);h.step++;return;}
  if(h.step===8){if(!h.check(d.snapCalibration.value.x===.5&&d.snapCalibration.value.y===.5,"actual radial origin follows pointer"))return;h.lock(v,650,650);h.draw(v,680,650,690,680);h.step++;return;}
  if(h.step===9){if(!h.check(d.snapGrid.mode===4&&h.sameCoord(h.last(a),1,150),"actual radial ray locked during stroke"))return;
      v.rotateView();v.zoomCenter(2);v.centerSelected();h.step++;return;}
  if(h.step===10){if(!h.check(v.viewRotation===30&&v.zoom===2&&h.armMode(d,2),"rotated zoom calibration star"))return;h.move(v,740,650);h.step++;return;}
  if(h.step===11){if(!h.check(d.snapCalibration.value.angle===0&&Math.abs(d.snapCalibration.value.spacing-30)<=1,"rotation inverse pointer document coordinates"))return;v.forceActiveFocus();if(!h.check(keys.keyClick(Qt.Key_Escape,Qt.NoModifier,0),"native Escape delivered"))return;h.step++;return;}
  if(h.step===12){if(!h.check(!d.snapCalibration&&d.snapGrid.mode===2&&d.snapGrid.parallel.spacing===30&&h.marks(a).length===3,"Escape restores prior committed parallel, no paint "+JSON.stringify(d.snapCalibration)+" mode="+d.snapGrid.mode+" marks="+h.marks(a).length+" focus="+v.activeFocus))return;
      if(!h.check(h.click(h.get("soulSnapReservedStar"))&&d.snapCalibration?.mode===2,"rotate/zoom diagonal calibration explicit star"))return;h.move(v,680,680);h.step=120;return;}
  if(h.step===120){if(!h.check(d.snapCalibration.value.angle===45,"exact document-space diagonal angle "+JSON.stringify(d.snapCalibration)))return;h.lock(v,680,680);h.draw(v,617,622,690,670);h.step=121;return;}
  if(h.step===121){const mark=h.last(a),start=mark.points[0];if(!h.check(Math.abs(start[0]-117)<1&&Math.abs(start[1]-122)<1&&mark.points.every(p=>Math.abs((p[0]-p[1])-(start[0]-start[1]))<.1),"rotated zoom diagonal starts between visual lines and preserves exact direction "+JSON.stringify(mark.points)))return;
      if(!h.check(h.click(h.get("soulSnapUndo"))&&h.marks(a).length===3,"actual Undo diagonal witness"))return;h.step=122;return;}
  if(h.step===122){      if(!h.check(h.click(h.get("soulSnapMode_1"))&&d.snapGrid.mode===1,"actual Off control"))return;v.displayGrid=true;h.draw(v,617,622,680,693);h.step=13;return;}
  if(h.step===13){const mark=h.last(a);if(!h.check(h.marks(a).length===4&&Math.abs(mark.points[0][0]-117)<1&&Math.abs(mark.points[0][1]-122)<1&&Math.abs(mark.points[mark.points.length-1][1]-193)<1&&v.displayGrid&&!h.get("soulSnapGuide"),"visual pixel grid does not snap with Off"))return;
      if(!h.check(h.selectMode(d,4)&&d.snapGrid.radial.x===.5,"Off then radial restores saved origin without recalibration"))return;h.step++;return;}
  if(h.step===14){d.togglePixelBrush();h.draw(v,619,624,651,663);h.step++;return;}
  if(h.step===15){const m=h.last(a);if(!h.check(m.tool==="pixel"&&!h.get("soulSnapAntialias").supported&&m.points[0][0]!==150&&m.points[0][1]!==150&&m.points.every(p=>p.every(Number.isInteger)),"Pixel Brush own integer cells not constrained by radial ruler"))return;
      const handle=h.get("soulSnapDivider_history");h.prior=d.snapRail.history;pointer.mousePress(handle,handle.width/2,handle.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(handle,handle.width/2+20,handle.height/2,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(handle,handle.width/2+20,handle.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
  if(h.step===16){if(!h.check(d.snapRail.history===h.prior+20,"real adjustable divider changes persisted group width"))return;h.capture(h.get("soulWidgetFrame"),"soul-snap-ruler-active");return;}
  if(h.step===17){d.togglePaneButton(1,1);for(let i=0;i<11;i++)v.rotateView();v.zoomCenter(1);v.centerSelected();if(!h.check(h.armMode(d,5),"circle mode then explicit star"))return;h.move(v,650,650);h.lock(v,650,650);h.step++;return;}
  if(h.step===18){if(!h.check(d.snapCalibration?.points.length===1&&d.snapGrid.mode===5,"first circle center click remains armed, no committed replacement"))return;h.move(v,680,650);h.lock(v,680,650);h.step++;return;}
  if(h.step===19){if(!h.check(!d.snapCalibration&&d.snapGrid.mode===5,"circle radius lock commits only after second click"))return;h.draw(v,710,650,650,710);h.step++;return;}
  if(h.step===20){const mark=h.last(a);if(!h.check(mark.points.length>5&&mark.points.every(p=>Math.abs(Math.hypot(p[0]-150,p[1]-150)-60)<2),"actual circle stroke follows radius, not chord "+JSON.stringify(mark.points)))return;
      if(!h.check(h.click(h.get("soulSnapReservedStar"))&&d.snapCalibration?.mode===5&&d.snapCalibration.points.length===0,"bare star starts fresh calibration dots"))return;
      h.lock(v,660,660);keys.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return;}
  if(h.step===21){if(!h.check(!d.snapCalibration&&d.snapGrid.mode===5&&Math.abs(d.snapGrid.circle.points[0][0]-.5)<.01,"cancel star recalibration retains committed circle"))return;
      if(!h.check(h.armMode(d,7),"arc star"))return;h.lock(v,590,650);h.lock(v,650,590);h.step++;return;}
  if(h.step===22){if(!h.check(d.snapCalibration?.points.length===2&&d.snapGrid.mode===7,"arc first two dots not committed"))return;h.lock(v,710,650);h.step++;return;}
  if(h.step===23){if(!h.check(!d.snapCalibration&&d.snapGrid.mode===7,"arc commits through third point"))return;h.draw(v,590,650,710,650);h.step++;return;}
  if(h.step===24){const mark=h.last(a);if(!h.check(mark.points.length>5&&mark.points.some(p=>p[1]<92)&&mark.points.every(p=>Math.abs(Math.hypot(p[0]-150,p[1]-150)-60)<2),"actual three-point arch follows curve not chord "+JSON.stringify(mark.points)))return;
      if(!h.check(h.armMode(d,8),"perspective explicit star"))return;h.step++;return;}
  if(h.step===25){h.lock(v,560,560);h.lock(v,740,560);h.step++;return;}
  if(h.step===26){if(!h.check(d.snapCalibration?.points.length===2&&d.snapGrid.mode===8,"perspective dots stay staged"))return;h.lock(v,650,680);h.step=261;return;}
  if(h.step===261){if(!h.check(d.snapCalibration?.points.length===3,"third point does not finish"))return;const p=v.screenAt(570,700);pointer.mouseDoubleClickSequence(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.step=27;return;}
  if(h.step===27){if(!h.check(!d.snapCalibration&&d.snapGrid.mode===8&&d.snapGrid.perspective.points.length===4,"actual perspective commit "+JSON.stringify(d.snapCalibration)+" "+JSON.stringify(d.snapGrid.perspective)))return;h.draw(v,650,650,710,590);h.step++;return;}
  if(h.step===28){const mark=h.last(a);if(!h.check(mark.points.length>=2&&mark.points.every(p=>Math.abs((p[0]-150)+(p[1]-150))<2),"real nearest vanishing-axis line "+JSON.stringify(mark.points)))return;if(!h.check(h.armMode(d,9),"new room mode inserted before stable perspective ID, only star arms"))return;h.move(v,650,620);h.lock(v,650,620);h.step=280;return;}
  if(h.step===280){if(!h.check(d.snapGrid.mode===9&&!d.snapCalibration&&Math.abs(d.snapGrid.room.x-.5)<.01&&Math.abs(d.snapGrid.room.y-.4)<.01,"actual one-point room horizon click"))return;h.capture(h.get("soulWidgetFrame"),"soul-snap-room-horizon");return;}
  if(h.step===281){h.draw(v,690,670,650,620);h.step=282;return;}
  if(h.step===282){const mark=h.last(a),start=mark.points[0];if(!h.check(Math.abs(start[0]-190)<1&&Math.abs(start[1]-170)<1&&mark.points.every(p=>Math.abs((p[0]-150)*50-(p[1]-120)*40)<50),"room vanishing ray through exact starting point "+JSON.stringify(mark.points)))return;
      h.draw(v,620,650,690,653);h.step=283;return;}
  if(h.step===283){const mark=h.last(a);if(!h.check(h.sameCoord(mark,1,150),"room orthogonal horizontal through exact press"))return;const saved=h.savedModes(d),markCount=h.marks(a).length;
      for(const mode of [2,3,4,5,7,9,8,1,9,8,1])if(!h.check(h.selectMode(d,mode)&&h.savedModes(d)===saved&&h.marks(a).length===markCount,"actual saved mode switch, no calibration, no ink "+mode))return;h.step=29;return;}
  if(h.step===29){const c=h.get("soulSnapStabilizer"),entry=h.get("soulSnapStabilizerValue"),strip=h.get("soulSnapRailScroll");const label=h.get("soulSnapStabilizerLabel");if(!h.check(c&&c.enabled&&entry&&label.text==="Stabilizer (Universal)"&&c.width>=40&&label.x+label.width<c.x,"actual active Pencil stabilizer entry and complete universal label"))return;strip.contentX=Math.max(0,strip.contentWidth-strip.width);h.click(entry);entry.selectAll();keys.keyClick(Qt.Key_4,Qt.NoModifier,0);keys.keyClick(Qt.Key_2,Qt.NoModifier,0);keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);h.step++;return;}
  if(h.step===30){if(!h.check(d.stabilizerFor("1:1")===42&&d.stabilizerFor("1:0")===0,"typed actual Enter committed independent Pencil value "+d.stabilizerFor("1:1")))return;
      const combo=h.get("soulSnapStabilizerPresets");pointer.mouseClick(combo,combo.width-5,combo.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
  if(h.step===31){const combo=h.get("soulSnapStabilizerPresets");if(!h.check(combo.popup.visible,"actual native preset dropdown opens"))return;const option=h.find(combo.popup.contentItem,"soulSnapStabilizerPresetsOption_3");if(!h.check(h.click(option),"actual preset item pointer"))return;h.step++;return;}
  if(h.step===32){if(!h.check(d.stabilizerFor("1:1")===20,"actual preset owner update"))return;d.togglePaneButton(1,2);const soft=h.get("soulSnapSoftEdge");if(!h.check(soft.supported&&soft.checked&&h.click(soft)&&!soft.checked,"actual Brush Soft Edge checkbox"))return;h.step++;return;}
  if(h.step===33){h.draw(v,620,630,680,660);if(!h.check(h.last(a).softEdge===false,"actual checkbox authored brush stroke"))return;
      d.selectSnapMode(8);h.step++;return;}
  if(h.step===34){if(!h.check(!h.get("soulSnapStabilizer").enabled&&d.snapGrid.mode===8&&d.stabilizerFor("1:1")===20,"active snap pauses but retains per-tool stabilization"))return;
      const divider=h.get("soulSnapDivider_aa"),strip=h.get("soulSnapRailScroll");h.prior=d.snapRail.aa;pointer.mousePress(divider,divider.width/2,divider.height/2,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(divider,divider.width/2+12,divider.height/2,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(divider,divider.width/2+12,divider.height/2,Qt.LeftButton,Qt.NoModifier,0);if(!h.check(d.snapRail.aa===h.prior+12,"actual new AA divider"))return;
      w.requestClose();h.step++;return;}

 }}
}
