import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulShortcutPolicy.js" as Shortcuts
ShellRoot {
 id:h;property int step:0;property int ticks:0;property int index:0;property bool busy:false;property string calibration:""
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;TestEvent{id:keys}}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function get(name){return find(w.contentItem,name)}
 function check(ok,why){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL modes",step,index,why);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function reveal(i){const s=get("soulPerspectiveScroll");if(!s||!i)return false;const y=i.mapToItem(s.contentItem,0,0).y;s.contentY=Math.max(0,Math.min(s.contentHeight-s.height,y-4));const q=i.mapToItem(s,0,0);return q.y>=-1&&q.y+i.height<=s.height+1;}
 function other(){const v=JSON.parse(JSON.stringify(w.layoutDraft.snapGrid));delete v.mode;return JSON.stringify(v);}
 function capture(item,next){busy=true;item.grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/perspective-modes.png"))h.check(false,"actual menu capture");else{busy=false;step=next;}})}
 Timer{interval:240;repeat:true;running:true;onTriggered:{
   if(h.busy)return;if(++h.ticks>160){h.check(false,"timeout");return;}
   const d=w.layoutDraft,a=w.artboardDraft,v=get("soulWorkspaceViewport"),catalog=Shortcuts.snapModes();if(!v||!w.layoutPreferences.loaded)return;
   if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){if(!check(d.snapGrid.mode===11&&!d.snapCalibration&&d.shortcutDraft.rows.find(r=>r.id==="snap-mode-6").chord==="Shift+3","cold mode restore and session-only rebind clean"))return;console.info("SOUL_PERSPECTIVE3D_PASS modes read");Qt.quit();return;}
   if(step===0){calibration=other();if(!check(click(get("soulRailTool_perspective")),"actual P menu"))return;step++;return;}
   if(step===1){const p=get("soulPerspectivePanel");if(!p)return;capture(p,2);return;}
   if(step===2){const m=catalog[index],row=get("soulPerspectiveMode_"+m.mode),rail=get("soulSnapMode_"+m.mode),hint=get("soulPerspectiveModeHint_"+m.mode),label=get("soulPerspectiveModeLabel_"+m.mode);
     if(!check(row&&rail&&hint&&label&&reveal(row)&&hint.text===(m.key?"Shift+"+String.fromCharCode(m.key):"")&&label.x+label.width<=hint.x&&row.mapToItem(get("soulPerspectiveScroll").contentItem,0,0).y===index*28,"ordered same manifest/right live chord"))return;
     if(!check(click(row)&&d.snapGrid.mode===m.mode&&row.selected&&rail.selected&&other()===calibration&&!d.snapCalibration,"pointer same canonical selection preserves calibrations"))return;
     index++;if(index===catalog.length){index=0;step++;}return;}
   if(step===3){const m=catalog[index],row=get("soulPerspectiveMode_"+m.mode);if(!m.key){step++;return;}row.forceActiveFocus();keys.keyClick(m.key,Qt.ShiftModifier,0);if(!check(d.snapGrid.mode===m.mode&&row.selected&&other()===calibration,"native shifted number with focused menu"))return;index++;return;}
   if(step===4){if(!check(click(get("soulPerspectiveBack")),"close P"))return;step++;return;}
   if(step===5){v.forceActiveFocus();step++;return;}
   if(step===6){if(!v.activeFocus)return;for(const m of catalog.filter(v=>v.key)){keys.keyClick(m.key,Qt.ShiftModifier,0);if(!check(d.snapGrid.mode===m.mode&&other()===calibration,"native workspace shifted number "+m.mode))return;}
     if(!check(click(get("soulRailTool_help")),"open actual central Hotkeys"))return;step++;return;}
   if(step===7){if(!get("soulHelpHotkeysTab"))return;if(!check(click(get("soulHelpHotkeysTab")),"actual Hotkeys page"))return;step++;return;}
   if(step===8){const row=get("soulHotkeyRow_snap-mode-6"),list=get("soulHotkeysScroll");if(!row||!list)return;list.reveal(row);step++;return;}
   if(step===9){const button=get("soulHotkeyCapture_snap-mode-6");if(!check(button?.labelText==="Shift+3"&&click(button),"actual configurable row capture"))return;step++;return;}
   if(step===10){if(!get("soulHotkeyCaptureFocus")?.activeFocus)return;keys.keyClick(Qt.Key_A,Qt.ShiftModifier,0);if(!check(d.shortcutDraft.rows.find(r=>r.id==="snap-mode-6").chord==="Shift+A","actual native rebind"))return;step++;return;}
   if(step===11){if(!check(click(get("soulHelpBack")),"close central Hotkeys"))return;step++;return;}
   if(step===12){v.forceActiveFocus();step++;return;}
   if(step===13){if(!v.activeFocus)return;keys.keyClick(Qt.Key_3,Qt.ShiftModifier,0);if(!check(d.snapGrid.mode===10,"old Shift+3 removed"))return;keys.keyClick(Qt.Key_A,Qt.ShiftModifier,0);if(!check(d.snapGrid.mode===6,"rebound native actual dispatch"))return;if(!check(click(get("soulRailTool_perspective")),"reopen P"))return;step++;return;}
   if(step===14){const hint=get("soulPerspectiveModeHint_6");if(!hint)return;if(!check(hint.text==="Shift+A","P live rebound right hint"))return;const add=get("soulPerspectiveLayerAdd");if(!check(reveal(add)&&add.mapToItem(get("soulPerspectiveScroll").contentItem,0,0).y>get("soulPerspectiveMode_11").mapToItem(get("soulPerspectiveScroll").contentItem,0,0).y&&click(add),"actual Add Perspective below mode rows"))return;step++;return;}
   if(step===15){if(!check(a.layerList(a.selectedBoard).filter(l=>a.isPerspectiveLayer(l)).length===2&&d.snapGrid.mode===11,"Add actual two independent layer rows, classic mode"))return;const tab=get("soulArtboardTab_"+a.selectedId);if(!check(tab&&pointer.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual text focus"))return;step++;return;}
   if(step===16){const input=get("soulArtboardTabRename_"+a.selectedId);if(!input||!input.activeFocus)return;keys.keyClick(Qt.Key_1,Qt.ShiftModifier,0);if(!check(d.snapGrid.mode===11,"native text focus protected from Shift+number"))return;input.cancel();w.requestClose();step++;return;}
   if(step===17){const p=w.layoutPreferences;if(p.saving)return;if(!check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"actual persisted mode selection"))return;console.info("SOUL_PERSPECTIVE3D_PASS modes write");Qt.quit();}
 }}
}
